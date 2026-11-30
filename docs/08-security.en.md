# 08. Act: Security (~8 min)

**Servers:** both. **Core idea:** there are two control models, and you should know which one you are using.

| | Open-source MCP | Managed MCP |
|---|---|---|
| Who limits | **You**, in the MCP config | **Confluent**, based on the identity's RBAC |
| Credentials | API keys on your machine | OAuth as yourself (or API key) |
| Auditing | Whatever you set up | Each call is logged as `mcp.tools/call.<tool>` |

> **Verification status:** A, B and C were tested. With `read_only` the Platform connection keeps 7 tools and Cloud 27; `delete-topics` answers *Tool not found*; `explain-disabled-tools` lists each blocked tool and why; `--block-tools` blocks just those and leaves `produce-message`. On the managed server, the read-only account is rejected with `FORBIDDEN` when it calls `restart_connector`. OAuth from Claude Code against the global server was tested by the author (act 07). Not tested: where the audit log is read.

## A. Read-only mode (open-source)

Switch the active profile to the read-only one. The server is already registered (document 03) and the command is the same: only the file changes.

```bash
cd mcp
cp config.readonly.yaml config.yaml
```

Restart Claude Code (from `mcp/`, with the variables exported) and ask:

> List the configured connections and which tools each one has.

With `read_only: true`, state-changing tools are disabled. Now try:

> Delete the topic `demo.orders` on `platform`.

The agent should not be able to. Ask it why:

> Why can't you delete topics?

Tool: `explain-disabled-tools`. Having the agent itself explain the block is the most visual moment of the act.

## B. Filter specific tools

Instead of blocking everything, block only the destructive ones:

```bash
cd mcp
cp config.admin.yaml config.yaml
claude mcp remove confluent
claude mcp add confluent -- npx -y @confluentinc/mcp-confluent --config config.yaml --block-tools delete-topics,delete-schema
```

`--allow-tools` does the opposite: an allow list. It is applied before `--block-tools`.

> If your organization limits MCP servers to exact commands, this registration with `--block-tools` **will be rejected** (it is not one of the allowed forms). That is a limit of that policy, not of the server: `--block-tools` was tested over stdio. In that case, do this part A with read-only mode and describe it out loud.

## C. RBAC with the managed MCP

Register the server through OAuth (document 03; `confluent-mcp-global` for the global one, `confluent-mcp-regional` for the regional one) and act as yourself:

> List my environments and clusters.

> List the topics of the demo cluster and describe `demo.orders`.

And the key test: use an identity with **fewer permissions**, the `demo-mcp-readonly` service account (roles `DeveloperRead` on topics and subjects, `DataDiscovery` on the environment). Its Cloud API key from Terraform reaches the **global** server. For the **regional** one it needs a Global API key, created by hand:

```bash
confluent api-key create --resource global --service-account <id_of_demo-mcp-readonly> --description "readonly global"
echo -n '<api_key>:<api_secret>' | base64
claude mcp add --transport http confluent-mcp-readonly-regional \
  "https://mcp.eu-west-1.aws.confluent.cloud/mcp/v1/organizations/<ORG_ID>" \
  --header "Authorization: Basic <base64_value>"
```

What was verified with that identity:

- **The tool list is the same for everyone.** The read-only account also sees `restart_connector`; permission is checked **when you call it**, not when listing.
- **Calling it is rejected:** `restart_connector` answers `FORBIDDEN: insufficient permissions` for the read-only account, while the admin account gets past that check.
- **Reading works** on the regional server: `list_kafka_topics`, `describe_kafka_topic`, `list_schema_subjects` and `consume_kafka_messages`.

Try it with the agent connected as read-only:

> Restart the connector `<name of an existing connector>`.

It will try and receive the permission error. That is what sets it apart from `read_only`, where the tool does not even exist.

> Access depends on the **credential**, not the endpoint. OAuth with Claude Code worked against the global server (act 07).

Actions that do change things on the managed server: `restart_connector`, `update_connector_config`, `create_flink_statement`, `delete_flink_statement`. The documentation recommends **turning off auto-approve** in the client for them.

## D. Auditing

The managed server's documentation says each call is logged with the method `mcp.tools/call.<tool_name>`. Where to read it in your organization was not verified here: confirm it in Confluent Cloud's audit log documentation before the demo, and prepare a screenshot.

## An honest warning

With the open-source server, `read_only` and `--block-tools` **only protect against this agent**. The credentials remain in your `secrets.env`, and this demo's Platform broker has no authentication: any other client could delete topics. Real control needs RBAC or ACLs on the cluster itself, which is what the managed server offers and what **this MCP cannot configure** (see document 09).

Next: [09. Wrap-up and limits](09-wrapup-limits.en.md)
