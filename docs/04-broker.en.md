# 04. Act: Broker (~8 min)

**Server:** open-source MCP. **Goal:** let the audience see the same flow on **Platform** and **Cloud**, with a single agent.

> **Before you start:** open Control Center at http://localhost:9021 (Topics) in a separate window to watch changes appear.
>
> **Verification status:** all prompts were run on Platform and Cloud (over stdio) and work. The agent leaves an `Empty` consumer group named `mcp-confluent-<uuid>` after each consume.

> **The acts are chained.** From here on **everything is Avro**. This act creates the topic `demo.orders` and registers the schema `demo.orders-value`. Acts 05 and 06 reuse both, so **do not delete them** at the end of this act. If you rehearse and want to start over, use the reset in the [run sheet](runbook.en.md).

## 0. Introduce the connections

> List the configured connections and which tools each one has.

Key message: one MCP, two connections. Platform has **12 tools**; Cloud has more (43 in the tested version) because it also exposes the Cloud management API.

## 1. Discovery (Cloud only)

> On the `cloud` connection, which environments and clusters do I have?

Tools: `list-environments`, `list-clusters`.

## 2. Same flow on Platform and Cloud

**How all this is done:** there is no UI or CLI involved. You type the prompt in Claude Code and the agent picks and calls the MCP tool (the tool and its arguments show in the terminal). Control Center and `curl` are only to **verify** what it did.

Repeat each prompt swapping `platform` for `cloud`.

1. > On the `platform` connection, list the topics.
   Tool: `list-topics`.

2. > On `platform`, create the topic `demo.orders` with 3 partitions.
   Tool: `create-topics`. **Show it appearing in Control Center.**

3. > On `platform`, register in Schema Registry the subject `demo.orders-value` with this Avro schema:
   ```json
   {"type":"record","name":"Order","fields":[
     {"name":"id","type":"long"},
     {"name":"amount","type":"double"},
     {"name":"created_at","type":"string"}]}
   ```
   Tool: `create-schema` (arguments: `subject`, `schemaType` AVRO, `schema`). Expected answer (verified): `Successfully registered schema for subject "demo.orders-value". Schema ID: 1, version: 1`. On Cloud the ID starts at `100001`.
   **Check that it was registered** before moving on: `curl -s http://localhost:8081/subjects` must return `["demo.orders-value"]`. On Cloud you see it in the console or with `list-schemas`.

4. > On `platform`, produce 5 orders to `demo.orders` serialized in Avro with Schema Registry, using the already registered schema of `demo.orders-value`. Use `id` from 1 to 5, `amount` = id × 10.5 and `created_at` with today's date. The `id` is the message key.
   Tool: `produce-message` (with `useSchemaRegistry: true` and `schemaType: AVRO`). It reuses the schema from step 3 (verified: you do not need to repeat it). If the agent does not use Schema Registry, the message is still written, with no error and no schema: repeat the prompt asking for it explicitly.

5. > Consume the messages from `demo.orders` from the beginning.
   Tool: `consume-messages`. The values come back **already deserialized** from Avro.

6. > How many messages are in each partition of `demo.orders`?
   Tool: `get-partition-offsets`.

7. > Which consumer groups exist and which has the most lag?
   Tools: `list-consumer-groups`, `describe-consumer-group`, `get-consumer-group-lag`. The consume in step 4 leaves an `Empty` group `mcp-confluent-<uuid>` (no members, so no lag to show); on Platform the Control Center ones show up too.

## 3. Cloud only: topic configuration

> On `cloud`, show me the configuration of `demo.orders` and change retention to 3 days.

Tools: `get-topic-config`, `alter-topic-config`. **They do not exist on Platform**: use the chance to say so.

## What to say

- Platform only covers topics, produce/consume, consumer groups and schemas.
- Everything else (topic configuration, connectors, metrics, billing, tags) is **Cloud only**.
- The agent picks the tool; you just describe what you want.

Next: [05. Act: Schema Registry](05-schema-registry.en.md)
