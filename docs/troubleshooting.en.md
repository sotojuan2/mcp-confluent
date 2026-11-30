# Common problems

Every entry here **happened or was reproduced** while building the demo, except where marked *not reproduced*.

## Platform (Docker)

| Symptom | Cause | Fix |
|---|---|---|
| `docker compose up` seems to finish but nothing runs | The Docker daemon is not running | Start Docker Desktop; check with `docker info` |
| `prometheus`, `alertmanager` or `control-center` exit; the logs say `NoSuchFileException` | The configuration files were not generated into `platform/vol/config` | `cd platform && docker compose down && rm -rf vol && docker compose up -d`. The `config-init` service regenerates them |
| Control Center is empty at first (*not reproduced*) | Metrics take a few minutes to arrive | Wait. The whole stack used about 6 GB of memory: give Docker at least 8 GB |
| A port is in use (9092, 8081, 9021, 9090, 9093) (*not reproduced*) | Another service holds it | Stop that service or change the port in `docker-compose.yml` |

## Terraform

| Symptom | Cause | Fix |
|---|---|---|
| Authentication error, or "No value for required variable" (*not reproduced*) | `TF_VAR_confluent_cloud_api_key` / `_secret` are not exported **in this terminal** | `[ -n "$TF_VAR_confluent_cloud_api_key" ] && echo set`, then export them again (document 02) |
| A transient 403 while creating role bindings or keys (*not reproduced*; the provider documents it) | The role binding has not propagated yet | Wait about 90 s and run `terraform apply` again |
| `apply` takes about 2 minutes | Normal: role bindings and API keys are slow | Wait |

## Open-source MCP

| Symptom | Cause | Fix |
|---|---|---|
| `claude mcp add` answers *not allowed by enterprise policy* | Your organization's Claude Code policy blocks adding servers | The policy probably allows exact commands only. Use the form in document 03 (`--config config.yaml`, no `-c`, no `-e`; secrets exported in the terminal). If it is still rejected, ask your Claude Code administrator; the managed servers can be checked with `curl` (see below) |
| The server fails at startup, or `cloud` is missing | A `${VAR}` in the YAML is missing: you did not export `mcp/secrets.env` before running `claude`, or you ran it outside `mcp/` | `cd mcp && set -a; source ./secrets.env; set +a` and run `claude` again from there. If the file is incomplete, regenerate it (document 02, step 4) |
| The Cloud connection does not connect | `CLOUD_BOOTSTRAP` still carries the `SASL_SSL://` prefix | Remove it: only `host:port` (the document 02 block does it) |
| `Tool X not found` | The connection is `read_only`, or the tool is in `--block-tools` | Ask `explain-disabled-tools`; to restore it, `cd mcp && cp config.admin.yaml config.yaml` and restart Claude Code |
| `Invalid option: expected one of "cloud"\|"platform" at connectionId` | The agent did not say which connection | Say it in the prompt: "on `cloud`" / "on `platform`" |
| `npx` takes a long time the first time | It downloads the package | Wait; later runs are immediate |
| `npx ...@1.6.1` hangs | *Not understood*: it hung in the author's environment | Use `npx -y @confluentinc/mcp-confluent` without a version |
| After evolving a schema, a produce loses the new field | The server caches the previous schema when producing without an explicit one | Give the new schema in the prompt, or restart the MCP (act 05, step 3) |

## Managed MCP

| Symptom | Cause | Fix |
|---|---|---|
| The regional server answers **404** | A Cloud API key does not work on the regional server | Use a **Global** API key (document 03) |
| `FORBIDDEN: insufficient permissions` | The identity lacks the role for that tool | Expected for the read-only account on `restart_connector`: it is the demonstration of act 08 C |

To check the global managed server without Claude Code (tested; pass your base64 key):

```bash
curl -s -X POST https://api.confluent.cloud/mcp/v1 \
  -H "Authorization: Basic <base64_key_secret>" \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"list_environments","arguments":{}}}'
```

The regional server answers in event-stream form (lines starting with `data:`); the global one answers plain JSON. There is no equally simple one-liner for the open-source server that was tested: register it and ask `list-configured-connections`.

## Lightning Tables

| Symptom | Cause | Fix |
|---|---|---|
| `FE_TABLE_NOT_AVAILABLE` | The table is still provisioning | Wait and retry |
| `FE_CUSTOMER_NOT_FOUND` | The Kafka topic was deleted and recreated under an existing table | Delete the table and enable it again (act 06, step 2) |
| `MT_SCHEMA_ERROR ... a required field was added` | The schema got a required field | Register a version with an optional (nullable) field instead (act 05, step 2) |
| `QE_UNSUPPORTED_AGGREGATION` | `COUNT(*)` or `GROUP BY` | Not supported: use `SELECT ... LIMIT` |
| The table does not match the topic data | The topic holds plain JSON, not Avro | Recreate the topic and produce with the schema (act 04) |

## Act 07: connector and consumer

| Symptom | Cause | Fix |
|---|---|---|
| Connector `JSOTO-datagen-orders` is `FAILED` with `Missing write permission on topic(s) "demo.datagen-orders"` | The connector's WRITE/DESCRIBE ACLs on the topic are missing (for example, after `terraform apply -var connector_access=false`) | `terraform -chdir=cloud/terraform apply` and then `restart_connector` |
| After restoring the ACLs, the connector is still `FAILED` | The task does not recover by itself, and ACLs take time to propagate: a restart 20 s after the `apply` was not enough | Wait ~1 min and restart again. The second restart, ~2 min later, left the connector `RUNNING` in about 15 s |
| `restart_connector` returns `restart_requested: true` but the connector does not start | It only means "request accepted" | Confirm the state with `get_connector_status` |
| `list_connectors` shows `FAILED` but not the cause | The list carries no trace | Call `get_connector_status` or `get_connector_error_summary`. `get_connector_logs` (`ERROR` level) returns the Connect stacktrace without naming the topic |
| `query_metrics` for `consumer_lag_offsets` returns `{"data":[]}` | The group never existed: the metric only has points while the group exists | Start the consumer (`scripts/consumer.sh start`) and wait a few minutes |
| The metric's lag is behind `get-consumer-group-lag` | Telemetry arrives ~2-3 min late; the open-source tool asks the broker live | Expected: use the live tool for the current state |
| The Datagen connector rejects the Avro schema (`Regex annotation is disallowed in the schema`) | Datagen does not accept `regex` | Use `options` or `range`, with `arg.properties` inside each field's `type` object (the Terraform already does it) |
| The telemetry API does not answer at the documentation's `.com` URL (*not reproduced*) | The documentation uses an example domain | Use `https://api.telemetry.confluent.cloud/v2/metrics/cloud/query` |
| `scripts/consumer.sh logs` shows nothing or the container does not exist | The consumer is not running | `scripts/consumer.sh status` and `scripts/consumer.sh start` |
