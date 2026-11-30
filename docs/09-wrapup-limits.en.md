# 09. Wrap-up and limits (~3 min)

## What you have seen

- **One agent, two worlds:** the same broker and schema flow against Platform and Cloud.
- **Two servers, two strengths:** the open-source one operates (creates, produces, registers); the managed one observes with your identity's RBAC.
- **Layered security:** `read_only` and tool filtering on your side; RBAC and auditing on Confluent's.

## What the MCP does not do (say it first)

| Topic | Status |
|---|---|
| Users, service accounts, API keys | **No tools** on either server |
| ACLs and role bindings | **No tools** on either |
| Platform | Partial coverage: topics, produce/consume, consumer groups and schemas (12 tools) |
| Topic configuration, connectors, metrics, billing, tags | Cloud only |
| Managed server | Mostly read-only. Cannot create topics or schemas, no Tableflow |
| Managed server with Platform | Does not work with local Confluent Platform |

## For the users part: the CLI

Since the MCP does not cover it, show the CLI as a complement:

```bash
confluent iam user list
confluent iam service-account list
confluent iam rbac role-binding list --current-user
```

Show the output and frame it as a clear gap: it is where a future MCP or an agent with CLI access would add value. Exact commands may vary with your CLI version; check them with `confluent iam --help` before the demo.

## Out of scope for this demo

Flink and Tableflow. They exist in the open-source server and (Flink only) in the managed one; they were left out on purpose.

## Closing message

An MCP does not replace the cluster's access control: it **uses** it. Pick the server according to the risk you are willing to take.

Next: [99. Cleanup](99-cleanup.en.md)
