# 05. Act: Schema Registry (~6 min)

**Server:** open-source MCP (Platform and Cloud). **Goal:** data governance with schemas and, on Cloud, tags.

> **Verification status:** run on Platform and Cloud (over stdio): list, evolve with an optional field, produce with the new version and tags all work. Schema IDs differ: they start at `1` on Platform and at `100001` on Cloud.

> **Chained act:** it starts from the topic and the schema that act 04 left behind. If you skipped act 04, run it first (or its steps 2.2, 2.3 and 2.4).

## 1. Initial state

> On `platform`, list the registered schemas.

Tool: `list-schemas`. `demo.orders-value` should be there: **you registered it in step 2.3 of act 04** with `create-schema`, and `produce-message` reused it in 2.4 when serializing in Avro.

Check it in Control Center, or with:

```bash
curl -s http://localhost:8081/subjects     # expected: ["demo.orders-value"]
```

> **If it returns `[]`:** act 04 was not done on `platform` (the topic `demo.orders` does not exist there) or step 2.3 was skipped. Go back to step 2.3 of act 04.

## 2. Evolve the schema

> On `platform`, register a new version of `demo.orders-value` adding an optional field `status` (nullable string, default null).

Tool: `create-schema`. The Avro field is:

```json
{"name": "status", "type": ["null", "string"], "default": null}
```

> **It must be an optional field.** In the Cloud test, adding `status` as a required field (even with a default) made the Lightning Table of act 06 reject the schema with `MT_SCHEMA_ERROR`. Registering a nullable one fixed it. So this step also sets up act 06.

## 3. Produce with the new version

> Produce one more order to `demo.orders` with id 6, amount 60 and status PAID, serialized in Avro **with the new schema** (`id`, `amount`, `created_at` and the nullable `status`).

Tool: `produce-message`. **Spell out the new schema in the prompt.** In the test, a `produce-message` without an explicit schema kept using the *previous* version cached by the server and **silently dropped `status`** (no error). With the schema given explicitly the field was kept. Restarting the MCP also clears it. For a nullable field, the agent must send the value plain (`"PAID"`); wrapped as `{"string": "PAID"}` it was rejected in the test. If the agent errors, ask it to retry plain.

## 4. Repeat on Cloud

Do the same on the `cloud` connection (steps 1, 2 and 3). The Cloud schema IDs are different from Platform's: say it, it shows each registry is independent.

## 5. Cloud only: tags and discovery

> On `cloud`, create the tag `PII` and assign it to the topic `demo.orders`. Then tell me which topics carry the `PII` tag.

Tools: `create-topic-tags`, `add-tags-to-topic`, `search-topics-by-tag`. A good bridge to data governance.

## Do not delete the schema

The `delete-schema` tool exists: without `version` it deletes **all** versions. We do not use it here because act 06 needs the schema. Mention it as an example of why act 07 exists.

## What to say

- Schema Registry is the most "governable" part of the demo: what the agent registers is recorded in the registry itself.
- The **managed** MCP only reads schemas (`list_schema_subjects`, `read_schema_subject`). That leads into the next acts.

Next: [06. Act: Lightning Tables](06-lightning-tables.en.md)
