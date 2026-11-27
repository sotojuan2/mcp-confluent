# 06. Act: Lightning Tables (Cloud only, ~6 min)

**Scenario:** read the same data two ways: **consuming the topic** (open-source) versus **querying it with SQL** on a Lightning Table (Real-Time Context Engine MCP).

> **Verification status:** run end to end on Cloud (AWS `eu-west-1`, Standard): enabling the table, `listTopics`, `getMetadata`, `queryData` and the upsert all work. The documentation consulted still does not say whether the feature is preview or GA: confirm it before presenting.

## What it is

A Lightning Table materializes a Kafka topic into a table built for low-latency lookups and is queried with SQL. According to the documentation, it updates within 100 ms of data arriving in the topic, and you do not write consumers or manage Flink jobs. It is part of the *Real-Time Context Engine*, aimed at AI agents that need current state.

## Requirements (why the cluster is on AWS)

| Requirement | Detail |
|---|---|
| Cloud | **AWS only.** That is why the Terraform uses AWS `eu-west-1`. Azure and GCP are not listed as supported |
| Cluster | Basic, Standard, Enterprise or Dedicated |
| Topic | With a registered **schema** (Avro, Protobuf or JSON Schema) |
| Append mode | Default: ingests every record |
| Upsert mode | If `cleanup.policy` includes `compact`: the Kafka key is the primary key, last write wins and a null value deletes the key |
| Querying | A **Global API key** (a Cloud API key only manages, it cannot query) or OAuth |

Important: this act reuses the topic `demo.orders` and the schema `demo.orders-value` from acts 04 and 05.

## Step 1. Prepare the topic on Cloud

The topic `demo.orders` and its Avro schema (with the optional `status` field) already exist from acts 04 and 05. Check it with the open-source MCP (`cloud` connection):

> On `cloud`, describe the topic `demo.orders` and list its schemas.

For upsert mode the topic needs `cleanup.policy=compact`. Ask for it **before** enabling the table (the test was done in that order) with `alter-topic-config` (tested):

> Change `cleanup.policy` of `demo.orders` to `compact` on `cloud`.

If you skipped acts 04 and 05, create the data now:

> Create the topic `demo.orders` on `cloud` and produce 5 orders serialized in Avro with the schema `Order` (`id` long, `amount` double, `created_at` string), keyed by their `id`.

Always produce **with the schema**: if the topic holds plain JSON messages the Lightning Table does not match them. If that happened, delete and recreate the topic first (see the [run sheet](runbook.en.md)).

## Step 2. Enable the Lightning Table

**The open-source MCP has no tools for this** (checked against v1.6.1: there are no Lightning Tables tools). Enable it separately, using one of:

```bash
confluent rtce rtce-topic create --cloud aws --region eu-west-1 --topic-name demo.orders --description "demo" \
  --environment <ENV_ID> --cluster <LKC_ID> --wait
```

`--description`, `--cloud`, `--region` and `--topic-name` are required. With `--wait` it returns when the phase is `ACTIVE` (it took under a few minutes in the test).

Or in the console: Environments, your cluster, **Lightning Tables**, **Add Lightning Table**. It takes a few minutes to be ready.

> Terraform has the `confluent_rtce_topic` resource, but it is deliberately not in this repo: it needs the topic and its schema to exist already, and in this demo the agent creates them live.

## Step 3. Create the Global API key and connect the MCP

Querying needs a **Global API key** (the one our Terraform creates is a Cloud key and will not work). This key is created by hand, so Terraform does not delete it: document 99 covers it.

```bash
confluent api-key create --resource global --service-account <id_of_demo-mcp-admin> --description "lightning demo"
echo -n '<api_key>:<api_secret>' | base64
```

Register the Real-Time Context Engine server:

```bash
claude mcp add --transport http confluent-rtce \
  "https://mcp.eu-west-1.aws.confluent.cloud/mcp/v1/context-engine/organizations/<ORG_ID>/environments/<ENV_ID>/kafka-clusters/<LKC_ID>" \
  --header "Authorization: Basic <base64_value>"
```

It also supports OAuth (`--client-id claude-cli`), like the managed MCP in document 03.

## Step 4. Read the data both ways

**A. Consuming the topic** (open-source):

> Consume the messages from `demo.orders` on `cloud` from the beginning.

Tool: `consume-messages`. It returns the stream of messages as they are.

**B. Querying the Lightning Table** (Real-Time Context Engine):

> Which tables are available on the cluster?

> Describe the `demo.orders` table.

> Give me the order with `id` 3.

Server tools: `listTopics`, `getMetadata` and `queryData`. The documentation recommends that order. `getMetadata` takes `topic_name`; `queryData` takes `topic_name`, `query` and `max_result_rows` (required, max 200). The table exposes the Kafka key as a `key` column (bytes) plus one column per schema field. The SQL the agent generates will look like:

```sql
SELECT * FROM `demo.orders` WHERE id = 3;
```

It is **read-only**: it supports `SHOW TABLES`, `DESCRIBE`, and `SELECT` with `WHERE`, `ORDER BY` and `LIMIT`. Names with dots or hyphens go in backticks and are case-sensitive.

## Step 5. Upsert: the last value wins (if you compacted the topic)

> Produce another message to `demo.orders` serialized in Avro with key 3, `id` 3 and `amount` 999.

Then repeat the query for order 3. In the test, the query returned **only the latest version** (`amount` 999) while consuming the topic showed **both** messages (31.5 and 999), as long as compaction has not run yet.

## Step 6 (optional). A live stream with Datagen

To show the table fed by a continuous stream, ask the agent to create a **Datagen** connector (tool `create-connector`, Cloud only; Platform has no Connect). Tested configuration, with a custom Avro schema that generates ids from 1 to 10 into `demo.orders`:

> On `cloud`, create a DatagenSource connector named `JSOTO-datagen-orders` that writes Avro to `demo.orders` with a custom schema: `id` long between 1 and 10, `amount` double between 5 and 500 and `created_at` string with the values 2026-11-26 and 2026-11-27. Use `id` as the key, one record per second at most, with service account authentication (`<id_of_demo-mcp-admin>`).

Then ask it for `get-connector-status` and repeat the query from step 4B: new rows keep arriving.

What the test showed, so you are not surprised:

- **Datagen registers a new schema version** (it only adds `connect.name`; it is compatible).
- **Datagen options**: the `regex` annotation is rejected (`Regex annotation is disallowed in the schema`); use `options` or `range`.
- **Upsert did not hold with Datagen data**: the same key came back in many rows, while messages produced with `produce-message` did collapse into one. The cause was not identified. For this reason the upsert story (step 5) uses `produce-message`.
- **It is billed** (the console quotes about $0.038/hour plus usage). **Delete it** when done: the connector is not in Terraform.
- The console's *Sample Data* launcher produces **JSON Schema**, not Avro. To stay on Avro use the full Datagen configuration above.

## What to say

- Consuming gives you the **stream**; a Lightning Table gives you the **current state**, queryable by key, filter or range, without writing a consumer.
- It suits an AI agent: it asks in SQL instead of walking through a topic.
- Do not compare cost or latency with a consumer: the documentation does not contrast them and nothing was measured here.

## Limits worth mentioning

- `queryData` returns at most **200 rows** per query and has a **20 s** timeout. The API and the MCP share a request rate limit.
- No aggregations: `COUNT(*)` and `GROUP BY` answer `QE_UNSUPPORTED_AGGREGATION`. Use `SELECT ... LIMIT`.
- Right after enabling, queries can answer `FE_TABLE_NOT_AVAILABLE`: wait. If you delete and recreate the Kafka topic under an existing table, delete the table and enable it again.
- Console and CLI queries do not work over private networking.
- Billing is usage-based; the documentation consulted gives no figures.
- Permissions: on the MCP, `DeveloperRead` at cluster level lets you list, describe and query. At topic level it only lets you query. The documentation has a small discrepancy between pages about the exact roles; confirm against its access-control table before assigning them (the test used the `demo-mcp-admin` service account).

Next: [07. Act: Security](07-security.en.md)
