# Confluent MCP demo: Cloud + Platform

[Español](README.es.md)

A didactic demo for managing **Confluent Cloud** and **Confluent Platform** from an AI agent (Claude Code) using two MCP servers:

| Server | What it covers | Where it shines |
|---|---|---|
| [`mcp-confluent`](https://github.com/confluentinc/mcp-confluent) (open-source, local) | Cloud **and Platform**, with write access | Create topics, produce/consume, schemas |
| Confluent Cloud managed MCP (hosted by Confluent) | Cloud only, mostly read-only | Security: OAuth, RBAC, auditing |

Out of scope: Flink and Tableflow.

## Architecture

```mermaid
flowchart LR
  subgraph LOCAL["Your machine"]
    CC["Claude Code<br/>AI agent"]
    OSS["mcp-confluent<br/>open-source MCP<br/>read and write"]
  end
  subgraph PLAT["Docker: Confluent Platform 8.4.1"]
    BR["Kafka broker KRaft<br/>:9092"]
    SRP["Schema Registry<br/>:8081"]
    C3["Control Center<br/>:9021"]
  end
  subgraph CLOUD["Confluent Cloud: AWS eu-west-1"]
    KC["Kafka Standard cluster"]
    SRC["Schema Registry"]
    MG["Managed MCP<br/>global + regional<br/>mostly read-only, RBAC"]
    RT["Real-Time Context Engine MCP<br/>Lightning Tables"]
  end
  TF["Terraform"]
  CC -->|stdio| OSS
  OSS -->|"connection platform"| BR
  OSS -->|"connection platform"| SRP
  OSS -->|"connection cloud"| KC
  OSS -->|"connection cloud"| SRC
  CC -->|"HTTPS: OAuth or API key"| MG
  MG --> KC
  MG --> SRC
  CC -->|"HTTPS: Global API key"| RT
  RT --> KC
  C3 -.-> BR
  TF -.->|creates| CLOUD
```

- The **open-source MCP** runs locally as a child process of Claude Code and reaches both clusters: Platform without authentication, Cloud with API keys.
- The **managed MCP** and the **Real-Time Context Engine MCP** are hosted by Confluent: Claude Code reaches them over HTTPS and they only see Cloud.
- Access control differs: for the open-source MCP **you** limit it in the config (`read_only`, `--block-tools`); for the managed one **Confluent** applies the RBAC of the credential (act 07).

(The diagram uses Mermaid: it renders on GitHub and in most editors.)

## What is in the repo

```
platform/docker-compose.yml     Confluent Platform 8.4.1 (KRaft) + Schema Registry + Control Center
cloud/terraform/                Minimal Terraform: environment, Standard cluster (AWS eu-west-1), SR, service accounts
mcp/                            MCP configs (admin, read-only, Platform-only)
docs/                           Numbered demo steps, in Spanish and English
```

## Reading order

| # | Document | Time |
|---|---|---|
| 00 | [Prerequisites](docs/00-prerequisites.en.md) | 5 min |
| 01 | [Bring Platform up](docs/01-platform-up.en.md) | 5 min |
| 02 | [Cloud with Terraform](docs/02-cloud-terraform.en.md) | 15 min |
| 03 | [Connect the MCP to Claude Code](docs/03-connect-mcp.en.md) | 5 min |
| 04 | [Act: Broker](docs/04-broker.en.md) | 8 min |
| 05 | [Act: Schema Registry](docs/05-schema-registry.en.md) | 6 min |
| 06 | [Act: Lightning Tables (Cloud only)](docs/06-lightning-tables.en.md) | 8 min |
| 07 | [Act: Security](docs/07-security.en.md) | 8 min |
| 08 | [Wrap-up and limits](docs/08-wrapup-limits.en.md) | 3 min |
| 99 | [Cleanup](docs/99-cleanup.en.md) | 5 min |

Steps 00–03 are preparation. The live demo is acts 04–08 (~33 min). Also: the [run sheet](docs/runbook.en.md) (order, timings, reset between rehearsals) and [common problems](docs/troubleshooting.en.md). The acts are chained and everything is **Avro**.

## Verification status

| Part | Status |
|---|---|
| Platform (compose) | Tested from scratch. Control Center, Schema Registry and Prometheus respond |
| Open-source MCP against Platform without auth | Tested: 12 tools enabled, `list-topics` returns real topics |
| Terraform | `apply` run: 13 resources created on AWS `eu-west-1` (Standard) |
| Open-source MCP, `cloud` + `platform` connections | Tested (stdio): acts 04, 05 and the Lightning Tables scenario on both connections |
| Read-only mode and `--block-tools` (act 07 A, B) | Tested |
| Lightning Tables (act 06) | Tested: enabled, SQL query and upsert through the RTCE MCP. Datagen into the table: created and running, but upsert did not hold (see doc 06) |
| Full chain 04 → 05 → 06 from a clean state | Tested (stdio) |
| Managed MCP | Tested with API keys (global and regional) including a `FORBIDDEN` denial for the read-only account. **OAuth with Claude Code not tested** |
| Registering with `claude mcp add` (`--config config.yaml`) | Tested: it registers and connects. The `-c <path>` or `-e` form is rejected by an exact-commands policy |

Tests were run by talking to the MCP servers over stdio and HTTP, not from the Claude Code chat itself: the exact wording the agent generates may vary. Rehearse the prompts once before presenting.

## Warnings

- Control Center is the **2.x** series (next-gen, version 2.7.0), not 4.x.
- The Cloud Standard cluster **costs money** while it exists. Destroy it with document 99.
- Neither MCP manages users, service accounts, ACLs or role bindings. See document 08.
- Secrets (`mcp/secrets.env`, `*.tfvars`, Terraform state) are in `.gitignore`. Do not commit them.
