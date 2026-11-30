# Run sheet

One page to run the demo: what to prepare, the order and timing of the acts, how to start over between rehearsals, and what to do if something fails.

## Before the day

| Done | Step | Document |
|---|---|---|
| ☐ | Prerequisites installed, Docker with at least 8 GB assigned | [00](00-prerequisites.en.md) |
| ☐ | Platform up (`docker compose up -d`), Control Center open at http://localhost:9021 | [01](01-platform-up.en.md) |
| ☐ | `terraform apply` run and `mcp/secrets.env` generated | [02](02-cloud-terraform.en.md) |
| ☐ | MCP servers registered (Claude Code started from `mcp/` with `secrets.env` exported), `list-configured-connections` shows `cloud` and `platform` | [03](03-connect-mcp.en.md) |
| ☐ | For act 06: Lightning Table feature available in your org; Global API key ready | [06](06-lightning-tables.en.md) |
| ☐ | For act 07: managed global MCP registered through OAuth as `confluent-mcp-global` (and authenticated), connector `JSOTO-datagen-orders` `RUNNING`, and the consumer started (`scripts/consumer.sh start`) | [07](07-troubleshooting.en.md) |
| ☐ | For act 08 C: Global API key for `demo-mcp-readonly` ready, and a connector to try to restart | [08](08-security.en.md) |
| ☐ | **One full rehearsal**, then the reset below | this page |

## Order and timing

| Act | Min | Needs | Leaves behind |
|---|---|---|---|
| [04 Broker](04-broker.en.md) | 8 | Platform up; `cloud` connection | Topic `demo.orders` and subject `demo.orders-value` (Avro) on both connections |
| [05 Schema Registry](05-schema-registry.en.md) | 6 | Act 04 done | Schema v2 with the optional `status`; tag `PII` on Cloud |
| [06 Lightning Tables](06-lightning-tables.en.md) | 8 | Act 05 done; Global API key | `demo.orders` compacted and exposed as a table |
| [07 Troubleshooting](07-troubleshooting.en.md) | 10 | Terraform applied (act 02); managed global MCP registered and open-source MCP; Docker | Connector `RUNNING` and consumer running |
| [08 Security](08-security.en.md) | 8 | Admin and read-only configs | `mcp/config.yaml` holding the read-only profile |
| [09 Wrap-up](09-wrapup-limits.en.md) | 3 | | |

About 43 minutes. Acts 04 to 06 are **chained**: do not skip 04 and 05 before 06, and do not delete the topic or the schema in between. Act 07 uses another topic (`demo.datagen-orders`) and does not depend on them.

Tip: the Lightning Table takes a while to provision (`--wait` blocks until it is `ACTIVE`; the time was not measured). Start it and keep talking.

## Starting over between rehearsals

Use the **admin** config (the read-only one cannot delete). Ask the agent:

> Delete the topic `demo.orders` on `platform` and on `cloud`. Then delete the subject `demo.orders-value` on both: first a normal delete and then a permanent one (`permanent: true`).

The second call is needed: the first is a *soft delete*. On Platform the first answer may say `was soft deleted. Set permanent=true`; that is normal.

Then, from the terminal, remove what the agent cannot:

```bash
ENV_ID=$(terraform -chdir=cloud/terraform output -raw environment_id)
LKC_ID=$(terraform -chdir=cloud/terraform output -raw kafka_cluster_id)
confluent rtce rtce-topic delete demo.orders --environment "$ENV_ID" --cluster "$LKC_ID"
```

The `PII` tag can stay: creating it again answers with a success message that carries an "already exists" note inside, and it is harmless. If you registered the read-only MCP at the end of act 08, go back to the admin profile: `cd mcp && cp config.admin.yaml config.yaml` and restart Claude Code.

This procedure was run from the agent's tools (topics, subjects, table) and everything came back to the starting point.

### Getting the act 07 scenarios ready

```bash
terraform -chdir=cloud/terraform apply          # no variables: connector with all its permissions
```

If you come from a rehearsal with `connector_access=false`, the connector is still `FAILED`: about 1 min after the `apply` (ACL propagation), ask the agent for `restart_connector` on `JSOTO-datagen-orders` (or `confluent connect cluster ...`) and confirm `RUNNING` with `get_connector_status`. Then:

```bash
scripts/consumer.sh start
scripts/consumer.sh logs --once                 # check that records are arriving
```

## If something fails live

See [Common problems](troubleshooting.en.md). The three most likely:

1. **`Tool not found`**: you are on the read-only config. Ask `explain-disabled-tools` and, if it was not intended, go back to the admin profile (`cp config.admin.yaml config.yaml` in `mcp/`) and restart Claude Code.
2. **The agent forgot the connection**: say it in the prompt ("on `cloud`", "on `platform`").
3. **A Cloud call hangs or fails**: check you did not run out of time on a role binding or key (document 02), and that `mcp/secrets.env` is complete.

## When you finish

[99. Cleanup](99-cleanup.en.md). The Standard cluster is billed while it exists.
