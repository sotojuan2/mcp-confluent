# Hoja de ruta

Una página para ejecutar la demo: qué preparar, el orden y los tiempos de los actos, cómo empezar de cero entre ensayos y qué hacer si algo falla.

## Antes del día

| Hecho | Paso | Documento |
|---|---|---|
| ☐ | Prerrequisitos instalados, Docker con al menos 8 GB asignados | [00](00-prerequisites.es.md) |
| ☐ | Platform levantado (`docker compose up -d`), Control Center abierto en http://localhost:9021 | [01](01-platform-up.es.md) |
| ☐ | `terraform apply` ejecutado y `mcp/secrets.env` generado | [02](02-cloud-terraform.es.md) |
| ☐ | Servidores MCP registrados (Claude Code lanzado desde `mcp/` con `secrets.env` exportado), `list-configured-connections` muestra `cloud` y `platform` | [03](03-connect-mcp.es.md) |
| ☐ | Para el acto 06: Lightning Tables disponible en tu organización; Global API key lista | [06](06-lightning-tables.es.md) |
| ☐ | Para el acto 07 C: Global API key de `demo-mcp-readonly` lista, y un conector que intentar reiniciar | [07](07-security.es.md) |
| ☐ | **Un ensayo completo**, y después el reinicio de abajo | esta página |

## Orden y tiempos

| Acto | Min | Necesita | Deja |
|---|---|---|---|
| [04 Broker](04-broker.es.md) | 8 | Platform arriba; conexión `cloud` | Topic `demo.orders` y subject `demo.orders-value` (Avro) en ambas conexiones |
| [05 Schema Registry](05-schema-registry.es.md) | 6 | Acto 04 hecho | Schema v2 con el `status` opcional; etiqueta `PII` en Cloud |
| [06 Lightning Tables](06-lightning-tables.es.md) | 8 | Acto 05 hecho; Global API key | `demo.orders` compactado y expuesto como tabla |
| [07 Seguridad](07-security.es.md) | 8 | Configs admin y solo lectura | `mcp/config.yaml` con el perfil de solo lectura |
| [08 Cierre](08-wrapup-limits.es.md) | 3 | | |

Unos 33 minutos. Los actos están **encadenados**: no te saltes el 04 y el 05 antes del 06, ni borres el topic o el schema entre medias.

Consejo: la Lightning Table tarda en provisionarse (`--wait` bloquea hasta que está `ACTIVE`; el tiempo no se midió). Lánzala y sigue hablando.

## Empezar de cero entre ensayos

Usa la config **admin** (la de solo lectura no puede borrar). Pide al agente:

> Borra el topic `demo.orders` en `platform` y en `cloud`. Después borra el subject `demo.orders-value` en ambas: primero un borrado normal y luego uno permanente (`permanent: true`).

La segunda llamada es necesaria: la primera es un *borrado suave*. En Platform la primera respuesta puede decir `was soft deleted. Set permanent=true`; es normal.

Después, desde el terminal, elimina lo que el agente no puede:

```bash
confluent rtce rtce-topic delete demo.orders --environment <ENV_ID> --cluster <LKC_ID>
confluent connect cluster list --environment <ENV_ID> --cluster <LKC_ID>     # borra el Datagen si lo creaste
```

La etiqueta `PII` puede quedarse: volver a crearla responde con un mensaje de éxito que lleva dentro una nota de «ya existe», y es inofensivo. Si al final del acto 07 registraste el MCP de solo lectura, vuelve al perfil admin: `cd mcp && cp config.admin.yaml config.yaml` y reinicia Claude Code.

Este procedimiento se ejecutó con las tools del agente (topics, subjects, tabla) y todo volvió al punto de partida.

## Si algo falla en directo

Mira [Problemas habituales](troubleshooting.es.md). Los tres más probables:

1. **`Tool not found`**: estás con la config de solo lectura. Pregunta `explain-disabled-tools` y, si no era intencionado, vuelve al perfil admin (`cp config.admin.yaml config.yaml` en `mcp/`) y reinicia Claude Code.
2. **El agente olvidó la conexión**: dila en el prompt («en `cloud`», «en `platform`»).
3. **Una llamada a Cloud se cuelga o falla**: comprueba que no te quedaste a medias con un role binding o una key (documento 02) y que `mcp/secrets.env` está completo.

## Al terminar

[99. Limpieza](99-cleanup.es.md). El cluster Standard factura mientras exista.
