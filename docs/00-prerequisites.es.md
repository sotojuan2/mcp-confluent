# 00. Requisitos

## Herramientas locales

| Herramienta | Para qué | Comprobar |
|---|---|---|
| Docker Desktop (con Compose) | Confluent Platform | `docker compose version` |
| Terraform | Confluent Cloud | `terraform version` |
| Node.js y npx | Ejecutar `@confluentinc/mcp-confluent` | `npx --version` |
| Claude Code | Cliente MCP de la demo | `claude --version` |
| Confluent CLI (opcional) | Mostrar usuarios y role bindings en el acto 09 | `confluent version` |

Versiones con las que se probó: Docker 29, Compose 5, Terraform 1.16, Node 26, Claude Code 2.1.

## Cuenta de Confluent Cloud

1. Una cuenta con permisos para crear entornos y clusters.
2. Una **Cloud API key de administrador** (la usa Terraform; se crea a mano, ver documento 02). Necesita un rol como `OrganizationAdmin`.
3. El **ID de tu organización** (lo necesitas para el MCP gestionado). Aparece en la consola, en el menú de la organización.

## Antes de empezar

- Docker Desktop **tiene que estar en marcha**. Si `docker info` falla, no sigas.
- Puertos libres en tu máquina: `9092` (broker), `8081` (Schema Registry), `9021` (Control Center), `9090` (Prometheus), `9093` (Alertmanager), `9101` (JMX).
- Memoria: reserva unos 6 GB para Docker.

## Comprobación

```bash
docker info > /dev/null && echo "Docker OK"
terraform version
npx --version
claude --version
```

Siguiente: [01. Levantar Platform](01-platform-up.es.md)
