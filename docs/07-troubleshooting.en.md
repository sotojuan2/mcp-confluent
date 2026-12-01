# 07. Act: Troubleshooting with MCP (~10 min)

**Servers:** global managed MCP (scenario A: connector) and open-source MCP + managed MCP (scenario B: lag). **Core idea:** the agent diagnoses, you decide and fix.

> **Requires act [02](02-cloud-terraform.en.md) applied:** the topic, the connector, the service accounts and the ACLs already exist after `terraform apply`. It does not depend on acts 04 to 06 (it uses another topic).
>
> **Verification status:** both scenarios were run against Confluent Cloud AWS `eu-west-1` (connector through Terraform, ACL revoke and restore, Docker consumer, lag with both tools). The Claude Code screenshot in scenario A is the author's. Anything not run is marked *not tested*.

## Step 0. Prepare

See what Terraform created:

```bash
terraform -chdir=cloud/terraform output demo_connector_name demo_topic consumer_group_id
```

Start the consumer (Docker container `jsoto-demo-consumer`) and check that data arrives:

```bash
scripts/consumer.sh start
scripts/consumer.sh logs --once
```

Each line is `key<TAB>value` in Avro: `id` from 1 to 10, `amount` between 5 and 500, and `created_at` 2026-11-26 or 2026-11-27. Datagen produces about 2 messages per second (~120 per minute). (`max.interval=1000` is the **maximum** interval between records, not "one per second".)

Each identity has its minimal permission:

| Service account | Permissions |
|---|---|
| `JSOTO-demo-connector` | WRITE and DESCRIBE on the topic `demo.datagen-orders` (the 2 revoked in scenario A), DESCRIBE on the cluster and `ResourceOwner` on the subject `demo.datagen-orders-value` |
| `JSOTO-demo-consumer` | READ on the topic, READ on groups with prefix `JSOTO-demo-consumer` and `DeveloperRead` on the subject. It has its own Kafka and Schema Registry API keys |

> The script reads the consumer credentials from `terraform output`, and they stay visible with `docker inspect jsoto-demo-consumer`. It is a demo: do not do this in production.

## Step 1. Healthy state

With the global managed MCP (`confluent-mcp-global`, document [03](03-connect-mcp.en.md)):

> List the cluster's connectors and their state.

Tool: `list_connectors`. Expected: `JSOTO-datagen-orders` `RUNNING` and, if you have it, `sample_data` (the console launcher, JSON Schema, topic `sample_data_stock_trades`) also `RUNNING`.

## Scenario A. The connector fails for lack of permissions

**a) Break it.** Revoke the 2 topic ACLs (WRITE and DESCRIBE):

```bash
terraform -chdir=cloud/terraform apply -var connector_access=false
```

Terraform destroys 2 ACLs. The connector goes `FAILED` in about 50 s (measured).

**b) Ask the agent:**

> Look at the connectors again and tell me if any is failing.

Real example, from a Claude Code screenshot by the author (transcribed; the real session was in Spanish):

```
> Mira de nuevo los conectores y dime si alguno está fallando?

Called confluent-mcp-global

Sí, uno está fallando: JSOTO-datagen-orders. El otro, sample_data, sigue en RUNNING.

| Conector              | Estado  | Tarea 0                |
|-----------------------|---------|------------------------|
| JSOTO-datagen-orders  | FAILED  | USER_ACTIONABLE_ERROR  |
| sample_data           | RUNNING | RUNNING                |

Causa del fallo. El conector no tiene permiso de escritura sobre el topic
demo.datagen-orders. La traza dice:
kafka.topic: Missing write permission on topic(s) "demo.datagen-orders".
Es un problema de ACLs, no del conector en sí.

Datos del conector: es un DatagenSource con formato AVRO que genera pedidos
(id, amount, created_at). Usa la service account sa-6oxorn8.

Cuenta distinta: sample_data usa otra service account, sa-6oxo016, y sí puede
escribir en su topic.

Cómo arreglarlo. Hay que dar a sa-6oxorn8 permiso WRITE (y DESCRIBE) sobre el
topic demo.datagen-orders. Se puede hacer con una ACL en la consola, con la CLI
(confluent kafka acl create) o con Terraform. Si el topic no existe todavía, hay
que crearlo o conceder el permiso con prefijo. Después hay que reiniciar el
conector.

Puedo consultar get_connector_fix_recommendations para ver qué recomienda
Confluent. Cuando las ACLs estén aplicadas, puedo reiniciar el conector con
restart_connector, pero antes necesito tu confirmación.
```

In short: one connector is failing (`JSOTO-datagen-orders`, `FAILED`, `USER_ACTIONABLE_ERROR`), `sample_data` is `RUNNING`; the cause is a missing WRITE permission on `demo.datagen-orders` (an ACL problem); the fix is WRITE (and DESCRIBE) for the connector's service account, then a restart.

Point for the audience: the agent **proposes** the fix and the tool that modifies (`restart_connector`), but **asks for confirmation** before running it.

**c) Go deeper:**

> Why is JSOTO-datagen-orders failing? Give me the error summary, the logs and the recommendations.

Tools: `get_connector_status`, `get_connector_error_summary`, `get_connector_logs`, `get_connector_fix_recommendations`. Real verified output:

- `get_connector_status`: `connector.state` `FAILED`, task 0 `USER_ACTIONABLE_ERROR` and the trace: "The connector is not authorized to write to the designated topic. Please make sure the Kafka API key has write topic ACL enabled. … kafka.topic: Missing write permission on topic(s) "demo.datagen-orders"."
- `get_connector_logs` (`ERROR` level by default): "Task threw an uncaught and unrecoverable exception … Unrecoverable exception from producer send callback". It is the Connect stacktrace and it **does not name the topic**: the status and the error summary are more useful than the logs.
- `get_connector_fix_recommendations`: 4 recommendations (give WRITE to the service account `sa-…`, check `kafka.auth.mode`, check the topic name, create the topic if it does not exist).

Note: `list_connectors` does **not** carry the trace; call `get_connector_status` or `get_connector_error_summary`.

**d) Fix it (you).** Restore the ACLs:

```bash
terraform -chdir=cloud/terraform apply
```

**Wait ~1 min** for the ACLs to propagate and then ask:

> Restart the connector JSOTO-datagen-orders.

Tool: `restart_connector`. It needs an identity with permission: with the read-only one from [act 08](08-security.en.md) it would answer `FORBIDDEN`.

What was seen when testing:

- Restarting 20 s after the `apply` was **not enough**: it stayed `FAILED`.
- A second restart ~2 min later left the connector `RUNNING` in about 15 s.
- `restart_requested: true` only means "accepted": confirm with `get_connector_status`.
- The task does not recover by itself when the ACLs are restored: the restart is needed.

## Scenario B. The consumer stops and the lag grows

**a) Stop it:**

```bash
scripts/consumer.sh stop
```

`stop` only stops the container; the group's offset is kept in Cloud. Wait 1-2 min: Datagen keeps writing.

**b) With the open-source MCP** (`cloud` connection, live against the broker):

> On `cloud`, which consumer groups are there and do they have lag?

Tools: `list-consumer-groups` (the group `JSOTO-demo-consumer` shows `Empty`), `describe-consumer-group` ("is Empty with 0 member(s)") and `get-consumer-group-lag` ("has 212 message(s) of lag across 1 topic(s)", seen at ~100 s). The answer is immediate.

**c) With the managed MCP** (telemetry):

> Query the consumer_lag_offsets metric for the group JSOTO-demo-consumer over the last 30 minutes and tell me whether the lag grows.

Tools: `list_metrics` (to find it) and `query_metrics` with these arguments: `metric` `io.confluent.kafka.server/consumer_lag_offsets`, `cluster_id`, `consumer_group_id`, `group_by` `["metric.consumer_group_id","metric.topic"]`, `interval` `PT30M/now` and `granularity` `PT1M`.

Real verified series, stopping the consumer at 15:08:

| Time | Lag |
|---|---|
| 15:07 | 0 |
| 15:08 | 3 |
| 15:09 | 76 |
| 15:10 | 200 |
| 15:11 | 323 |
| 15:12 | 439 |

That is ~120 messages per minute, with a **2-3 min delay** in the telemetry. With the consumer active the lag was 0.

Contrast the two: the open-source one is **live**; telemetry is what a dashboard or an alert would show, and it arrives late.

Notes:

- The metric only has points while the group exists: if the consumer never started, it returns `{"data":[]}`.
- The telemetry REST API is `https://api.telemetry.confluent.cloud/v2/metrics/cloud/query` (the `.com` URL in the documentation is the docs one).
- The admin service account's Cloud API key can query metrics. For a new identity with least privilege, the documentation cites the `MetricsViewer` role (not tested).

**d) Fix it.**

```bash
scripts/consumer.sh start
```

About 1 min later, `get-consumer-group-lag` gave 7 messages, with the group `Stable` and 1 member. The consumer recovers by itself, **with no Terraform involved**.

## Is anyone reading? (metrics only)

The lag grows, but it is the **slowest** signal. To know whether a consumer is reading, without looking at Docker or the broker, the managed MCP has three other metrics. Ask the agent:

> Using the cluster metrics, tell me whether anyone is reading `demo.datagen-orders`: compare the records produced with the ones delivered to consumers, and the connections of the consumer's service account, over the last 10 minutes.

Tool: `query_metrics` with `cluster_id`, `interval` `PT10M/now`, `granularity` `PT1M` and these metrics:

| Metric | `group_by` | What it says |
|---|---|---|
| `io.confluent.kafka.server/received_records` | `["metric.topic"]` | What the connector **produces** (~110-127 per minute) |
| `io.confluent.kafka.server/sent_records` | `["metric.topic"]` | What is **delivered to consumers** |
| `io.confluent.kafka.server/active_connection_count` | `["metric.principal_id"]` | Open connections per service account (the consumer's is `consumer_sa_id`) |
| `io.confluent.kafka.server/consumer_lag_offsets` | `["metric.consumer_group_status","metric.consumer_group_member_id"]` | Who the group member is |

Real series, stopping the consumer at ~12:15 and starting it again at ~12:20 (UTC):

| Minute | Produced | Delivered | Consumer connections | Group member |
|---|---|---|---|---|
| 12:14 | 122 | 114 | 3 | `console-consumer-…` |
| 12:15 | 124 | 30 | 0 | `NONE` |
| 12:16 to 12:19 | 107 to 127 | **0** | **0** | `NONE` |
| 12:20 | 123 | 167 | 3 | |
| 12:21 | 125 | **638** | 5 | |

How to read it:

| Signal | A consumer is reading | Nobody is |
|---|---|---|
| Delivered vs produced | Similar | Delivered at **0** |
| Connections of the consumer's service account | Greater than 0 | **0** |
| Group member in `consumer_lag_offsets` | A real ID (`console-consumer-…`) | `NONE` |
| Lag | Stable | Grows ~120 per minute |

The 638 is the consumer draining the queue built up while it was stopped, plus the new records. When delivered equals produced again, it is caught up.

Notes:

- `sent_records` is **per topic**, not per group: it does not tell several consumers of the same topic apart. For that use `consumer_lag_offsets` with `consumer_group_id`.
- In the test, `sent_records` and the connections already reached the current minute while `consumer_lag_offsets` was a few minutes behind. To detect "someone is reading" do not wait for the lag. It is a single observation, not a measurement of each metric's delay.
- The last minute is always **partial**: a low value in the current minute is not a drop. It is corrected when the minute closes.
- With an empty group, `consumer_lag_offsets` labels the member `NONE`.

## What to say

- **Minimal permissions per component:** the connector and the consumer each have only what they need, so a missing permission breaks exactly one thing.
- The ACL error shows up in the MCP with the **concrete cause** (`Missing write permission on topic(s)`), not just "FAILED".
- The agent **proposes but does not run** what modifies things without your confirmation. And you fix it in Terraform, the source of truth.
- Lag: the open-source tool is **live**; the metric is **delayed telemetry**.

## Tools used

| Tool | MCP | Scenario |
|---|---|---|
| `list_connectors` | Global managed | Step 1, A |
| `get_connector_status` | Global managed | A |
| `get_connector_error_summary` | Global managed | A |
| `get_connector_logs` | Global managed | A |
| `get_connector_fix_recommendations` | Global managed | A |
| `restart_connector` | Global managed | A |
| `list_metrics`, `query_metrics` | Global managed | B, Is anyone reading? |
| `list-consumer-groups` | Open-source | B |
| `describe-consumer-group` | Open-source | B |
| `get-consumer-group-lag` | Open-source | B |

The managed server's arguments are `snake_case` (`environment_id`, `kafka_cluster_id`, `connector_name`); the open-source ones are `camelCase` and take `connectionId`.

Next: [08. Act: Security](08-security.en.md)
