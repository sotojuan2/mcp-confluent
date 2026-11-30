# Demo MCP de Confluent: Cloud + Platform

[English](README.en.md)

Demo didáctica para gestionar **Confluent Cloud** y **Confluent Platform** desde un agente de IA (Claude Code) con dos servidores MCP:

| Servidor | Qué cubre | Dónde brilla |
|---|---|---|
| [`mcp-confluent`](https://github.com/confluentinc/mcp-confluent) (open-source, local) | Cloud **y Platform**, con escritura | Crear topics, producir/consumir, schemas |
| MCP gestionado de Confluent Cloud (alojado por Confluent) | Solo Cloud, casi todo solo lectura | Seguridad: OAuth, RBAC, auditoría |

Quedan fuera: Flink y Tableflow.

## Arquitectura

```mermaid
flowchart LR
  subgraph LOCAL["Tu máquina"]
    CC["Claude Code<br/>agente de IA"]
    OSS["mcp-confluent<br/>MCP open-source<br/>lectura y escritura"]
    CONS["Consumer en Docker<br/>scripts/consumer.sh"]
  end
  subgraph PLAT["Docker: Confluent Platform 8.4.1"]
    BR["Kafka broker KRaft<br/>:9092"]
    SRP["Schema Registry<br/>:8081"]
    C3["Control Center<br/>:9021"]
  end
  subgraph CLOUD["Confluent Cloud: AWS eu-west-1"]
    KC["Kafka Standard cluster"]
    SRC["Schema Registry"]
    DG["Conector Datagen<br/>(Terraform)"]
    TP["topic demo.datagen-orders"]
    MG["MCP gestionado<br/>global + regional<br/>casi solo lectura, RBAC"]
    RT["MCP del Real-Time Context Engine<br/>Lightning Tables"]
  end
  TF["Terraform"]
  CC -->|stdio| OSS
  OSS -->|"connection platform"| BR
  OSS -->|"connection platform"| SRP
  OSS -->|"connection cloud"| KC
  OSS -->|"connection cloud"| SRC
  CC -->|"HTTPS: OAuth o API key"| MG
  MG --> KC
  MG --> SRC
  CC -->|"HTTPS: Global API key"| RT
  RT --> KC
  C3 -.-> BR
  DG -->|escribe Avro| TP
  TP --- KC
  CONS -->|lee el topic| TP
  MG -.->|conectores y métricas| DG
  OSS -.->|lag de consumer groups| TP
  TF -.->|crea| CLOUD
```

- El **MCP open-source** corre en local como proceso hijo de Claude Code y llega a los dos clusters: Platform sin autenticación, Cloud con API keys.
- El **MCP gestionado** y el **MCP del Real-Time Context Engine** los aloja Confluent: Claude Code llega a ellos por HTTPS y solo ven Cloud.
- El control de acceso es distinto: en el MCP open-source lo limitas **tú** en la config (`read_only`, `--block-tools`); en el gestionado **Confluent** aplica el RBAC de la credencial (acto 08).

(El diagrama usa Mermaid: se ve en GitHub y en la mayoría de editores.)

## Qué hay en el repo

```
platform/docker-compose.yml     Confluent Platform 8.4.1 (KRaft) + Schema Registry + Control Center
cloud/terraform/                Terraform: entorno, cluster Standard (AWS eu-west-1), SR, service accounts, conector Datagen
mcp/                            Configs del MCP (admin, solo lectura, solo Platform)
scripts/consumer.sh             Consumer Avro en Docker contra Cloud (acto 07)
docs/                           Pasos de la demo, numerados, en español e inglés
```

## Orden de lectura

| # | Documento | Tiempo |
|---|---|---|
| 00 | [Requisitos](docs/00-prerequisites.es.md) | 5 min |
| 01 | [Levantar Platform](docs/01-platform-up.es.md) | 5 min |
| 02 | [Cloud con Terraform](docs/02-cloud-terraform.es.md) | 15 min |
| 03 | [Conectar el MCP a Claude Code](docs/03-connect-mcp.es.md) | 5 min |
| 04 | [Acto: Broker](docs/04-broker.es.md) | 8 min |
| 05 | [Acto: Schema Registry](docs/05-schema-registry.es.md) | 6 min |
| 06 | [Acto: Lightning Tables (solo Cloud)](docs/06-lightning-tables.es.md) | 8 min |
| 07 | [Acto: Troubleshooting con MCP](docs/07-troubleshooting.es.md) | 10 min |
| 08 | [Acto: Seguridad](docs/08-security.es.md) | 8 min |
| 09 | [Cierre y límites](docs/09-wrapup-limits.es.md) | 3 min |
| 99 | [Limpieza](docs/99-cleanup.es.md) | 5 min |

Los pasos 00–03 son preparación. La demo en directo son los actos 04–09 (~43 min). Además: la [hoja de ruta](docs/runbook.es.md) (orden, tiempos, reinicio entre ensayos) y los [problemas habituales](docs/troubleshooting.es.md). Los actos están encadenados y todo es **Avro**.

## Estado de verificación

| Parte | Estado |
|---|---|
| Platform (compose) | Probado desde cero. Control Center, Schema Registry y Prometheus responden |
| MCP open-source contra Platform sin auth | Probado: 12 tools activas, `list-topics` devuelve topics reales |
| Terraform | `apply` ejecutado: 26 recursos creados en AWS `eu-west-1` (Standard): 13 base + 13 del flujo del acto 07 |
| MCP open-source, conexiones `cloud` + `platform` | Probado (stdio): actos 04, 05 y el escenario de Lightning Tables en ambas conexiones |
| Modo solo lectura y `--block-tools` (acto 08 A, B) | Probado |
| Lightning Tables (acto 06) | Probado: habilitación, consulta SQL y upsert con el MCP del RTCE. |
| Cadena completa 04 → 05 → 06 desde un estado limpio | Probado (stdio) |
| MCP gestionado | Probado con API keys (global y regional), incluido un rechazo `FORBIDDEN` para la cuenta de solo lectura. OAuth con Claude Code contra el servidor global (`confluent-mcp-global`): probado por el autor en su captura del acto 07. Regional por OAuth: sin probar |
| Conector Datagen, topic, service accounts y ACLs por Terraform (acto 07) | Probado |
| Revocación y restauración de ACLs (`connector_access`) y reinicio del conector | Probado: `FAILED` en ~50 s al revocar; tras restaurar, hay que esperar ~1 min y reiniciar |
| Escenario de lag (consumer parado, `get-consumer-group-lag` y `consumer_lag_offsets`) | Probado |
| Consumer en Docker (`scripts/consumer.sh`) | Probado |
| `terraform destroy` con el conector en marcha; rol `MetricsViewer` con una identidad nueva | Sin probar |
| Registro con `claude mcp add` (`--config config.yaml`) | Probado: se registra y conecta. La forma con `-c <ruta>` o `-e` la rechaza una política de comandos exactos |

Las pruebas se hicieron hablando con los servidores MCP por stdio y HTTP, no desde el chat de Claude Code: la redacción exacta del agente puede variar. Ensaya los prompts una vez antes de presentar.

## Advertencias

- Control Center usa la serie **2.x** (next-gen, versión 2.7.0), no la 4.x.
- El cluster Standard de Cloud **cuesta dinero** mientras exista. Destrúyelo con el documento 99.
- Ninguno de los dos MCP gestiona usuarios, service accounts, ACLs ni role bindings. Ver el documento 09.
- Los secretos (`mcp/secrets.env`, `*.tfvars`, el state de Terraform) están en `.gitignore`. No los subas.
