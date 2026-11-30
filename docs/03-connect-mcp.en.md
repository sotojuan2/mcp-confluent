# 03. Connect the MCP to Claude Code

We will register **two** MCP servers in Claude Code.

## A. Open-source MCP (Cloud + Platform)

The server is always registered with the same command, `npx -y @confluentinc/mcp-confluent --config config.yaml`; what changes is **which profile is copied into `mcp/config.yaml`**. It is the shortest form, and also the one accepted by organizations that limit MCP servers to a list of exact commands (in the author's, `-c <path>` or `-e` was rejected with *not allowed by enterprise policy*). Secrets are not passed with `-e`: you export them in the terminal and the server inherits them.

Work from the `mcp/` folder: `--config config.yaml` is a relative path.

### Option 1: Platform only (needs no Cloud and no secrets)

```bash
cd mcp
cp config.platform.yaml config.yaml
claude mcp add confluent -- npx -y @confluentinc/mcp-confluent --config config.yaml
```

### Option 2: Cloud + Platform

Requires document 02 to be done (`mcp/secrets.env`).

```bash
cd mcp
cp config.admin.yaml config.yaml
set -a; source ./secrets.env; set +a      # exports the variables in this terminal
claude mcp add confluent -- npx -y @confluentinc/mcp-confluent --config config.yaml
```

> The variables replace the `${VAR}` in the YAML. If one without a default is missing, the server fails at startup. Verified: the server reads them from the environment with no `-e`.

**Start Claude Code from that same terminal and from `mcp/`** (run `claude`), so it inherits the variables and finds `config.yaml`. If you open it elsewhere, the server will not see `cloud`. Check with `/mcp`.

> Tested with `@confluentinc/mcp-confluent` **1.6.1** (the latest published at the time). The tool counts in this guide come from that version. Pinning it as `@confluentinc/mcp-confluent@1.6.1` hung `npx` in the author's environment, so the commands are left unpinned.

### Check

Ask the agent:

> List the configured connections and which tools each one has.

Expected with option 1 (verified): one `platform` connection with **12 tools**. With option 2 (verified too), also a `cloud` connection with 43 tools. If something fails, check `mcp/secrets.env`.

> `npx @confluentinc/mcp-confluent --list-tools` is **not** suitable for this: it lists all tools whether or not they are active on your connections. Always ask the agent (`list-configured-connections`).

## B. Confluent Cloud managed MCP

Hosted by Confluent. There are two servers: **global** (environments, clusters, connectors, metrics) and **regional** (topics, schemas, Flink). You need your **organization ID** and the region.

### With OAuth (you sign in as yourself)

```bash
claude mcp add --transport http --client-id claude-cli confluent-mcp-global \
  "https://api.confluent.cloud/mcp/v1"

claude mcp add --transport http --client-id claude-cli confluent-mcp-regional \
  "https://mcp.eu-west-1.aws.confluent.cloud/mcp/v1/organizations/<ORG_ID>"
```

Inside Claude Code type `/mcp`, pick each server and press **Authenticate**. The browser opens. You act with **your** RBAC permissions.

Use exactly the name `confluent-mcp-global`: acts [07](07-troubleshooting.en.md) and [08](08-security.en.md) assume it is registered that way. OAuth against the global server from Claude Code was tested (the author's screenshot in act 07).

### With an API key (for the read-only role)

The credential goes in the `Authorization: Basic` header as `key:secret` in base64:

```bash
echo -n '<api_key>:<api_secret>' | base64
```

```bash
claude mcp add --transport http confluent-mcp-readonly \
  "https://api.confluent.cloud/mcp/v1" \
  --header "Authorization: Basic <base64_value>"
```

Mind which key works with which server (per Confluent's documentation):

| Key | Global server | Regional server |
|---|---|---|
| Global API key (recommended) | Yes | Yes |
| Cloud API key (what our Terraform creates for `readonly`) | Yes | No |
| Flink API key | No | Yes |

With the `demo-mcp-readonly` Cloud API key you only reach the **global** server. For the regional one with limited permissions, either create a Global API key for that service account in the console, or sign in via OAuth as a user with a limited role.

### Good to know

- It is mostly **read-only**. Only `restart_connector`, `update_connector_config`, `create_flink_statement` and `delete_flink_statement` change anything.
- It does **not** manage users, service accounts, API keys, ACLs or role bindings.
- The documentation does not say whether it is preview or GA, nor the full region list. Confirm before promising anything.
- Managed tool names use underscores: `list_environments`, `list_clusters`, `list_kafka_topics`, `describe_kafka_topic`, `consume_kafka_messages`, `list_schema_subjects`, `read_schema_subject`... Different from the open-source ones (hyphens).

Next: [04. Act: Broker](04-broker.en.md)
