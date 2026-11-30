# 00. Prerequisites

## Local tools

| Tool | Purpose | Check |
|---|---|---|
| Docker Desktop (with Compose) | Confluent Platform | `docker compose version` |
| Terraform | Confluent Cloud | `terraform version` |
| Node.js and npx | Run `@confluentinc/mcp-confluent` | `npx --version` |
| Claude Code | MCP client for the demo | `claude --version` |
| Confluent CLI (optional) | Show users and role bindings in act 09 | `confluent version` |

Versions tested: Docker 29, Compose 5, Terraform 1.16, Node 26, Claude Code 2.1.

## Confluent Cloud account

1. An account allowed to create environments and clusters.
2. An **admin Cloud API key** (used by Terraform; created by hand, see document 02). It needs a role such as `OrganizationAdmin`.
3. Your **organization ID** (needed for the managed MCP). It is shown in the console, in the organization menu.

## Before you start

- Docker Desktop **must be running**. If `docker info` fails, stop here.
- Free ports on your machine: `9092` (broker), `8081` (Schema Registry), `9021` (Control Center), `9090` (Prometheus), `9093` (Alertmanager), `9101` (JMX).
- Memory: reserve about 6 GB for Docker.

## Check

```bash
docker info > /dev/null && echo "Docker OK"
terraform version
npx --version
claude --version
```

Next: [01. Bring Platform up](01-platform-up.en.md)
