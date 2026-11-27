# Problemas habituales

Cada entrada **ocurrió o se reprodujo** mientras se construía la demo, salvo donde se indica *no reproducido*.

## Platform (Docker)

| Síntoma | Causa | Solución |
|---|---|---|
| `docker compose up` parece terminar pero no corre nada | El daemon de Docker no está arrancado | Arranca Docker Desktop; compruébalo con `docker info` |
| `prometheus`, `alertmanager` o `control-center` salen; los logs dicen `NoSuchFileException` | No se generaron los ficheros de configuración en `platform/vol/config` | `cd platform && docker compose down && rm -rf vol && docker compose up -d`. El servicio `config-init` los regenera |
| Control Center aparece vacío al principio (*no reproducido*) | Las métricas tardan unos minutos en llegar | Espera. Todo el stack usó unos 6 GB de memoria: da a Docker al menos 8 GB |
| Un puerto está ocupado (9092, 8081, 9021, 9090, 9093) (*no reproducido*) | Otro servicio lo usa | Para ese servicio o cambia el puerto en `docker-compose.yml` |

## Terraform

| Síntoma | Causa | Solución |
|---|---|---|
| Error de autenticación, o «No value for required variable» (*no reproducido*) | `TF_VAR_confluent_cloud_api_key` / `_secret` no están exportadas **en este terminal** | `[ -n "$TF_VAR_confluent_cloud_api_key" ] && echo set`, y expórtalas de nuevo (documento 02) |
| Un 403 transitorio al crear role bindings o keys (*no reproducido*; lo documenta el provider) | El role binding aún no se propagó | Espera unos 90 s y vuelve a lanzar `terraform apply` |
| El `apply` tarda unos 2 minutos | Normal: los role bindings y las API keys son lentos | Espera |

## MCP open-source

| Síntoma | Causa | Solución |
|---|---|---|
| `claude mcp add` responde *not allowed by enterprise policy* | La política de Claude Code de tu organización bloquea añadir servidores | Probablemente la política solo permite comandos exactos. Usa la forma del documento 03 (`--config config.yaml`, sin `-c` ni `-e`; secretos exportados en el terminal). Si aun así se rechaza, pregunta a quien administre Claude Code; los servidores gestionados se pueden comprobar con `curl` (ver abajo) |
| El servidor falla al arrancar, o `cloud` no aparece | Falta alguna `${VAR}` del YAML: no exportaste `mcp/secrets.env` antes de lanzar `claude`, o lo lanzaste fuera de `mcp/` | `cd mcp && set -a; source ./secrets.env; set +a` y relanza `claude` desde ahí. Si el fichero está incompleto, regéneralo (documento 02, paso 4) |
| La conexión Cloud no conecta | `CLOUD_BOOTSTRAP` aún lleva el prefijo `SASL_SSL://` | Quítalo: solo `host:port` (el bloque del documento 02 lo hace) |
| `Tool X not found` | La conexión es `read_only`, o la tool está en `--block-tools` | Pregunta `explain-disabled-tools`; para restaurarla, `cd mcp && cp config.admin.yaml config.yaml` y reinicia Claude Code |
| `Invalid option: expected one of "cloud"\|"platform" at connectionId` | El agente no dijo qué conexión | Dila en el prompt: «en `cloud`» / «en `platform`» |
| `npx` tarda mucho la primera vez | Descarga el paquete | Espera; las siguientes son inmediatas |
| `npx ...@1.6.1` se cuelga | *No entendido*: se colgó en el entorno del autor | Usa `npx -y @confluentinc/mcp-confluent` sin versión |
| Tras evolucionar un schema, un produce pierde el campo nuevo | El servidor cachea el schema anterior al producir sin uno explícito | Indica el schema nuevo en el prompt, o reinicia el MCP (acto 05, paso 3) |

## MCP gestionado

| Síntoma | Causa | Solución |
|---|---|---|
| El servidor regional responde **404** | Una Cloud API key no sirve en el servidor regional | Usa una API key **Global** (documento 03) |
| `FORBIDDEN: insufficient permissions` | La identidad no tiene el rol para esa tool | Esperado para la cuenta de solo lectura en `restart_connector`: es la demostración del acto 07 C |

Para comprobar el servidor gestionado global sin Claude Code (probado; pasa tu clave en base64):

```bash
curl -s -X POST https://api.confluent.cloud/mcp/v1 \
  -H "Authorization: Basic <clave_secreto_base64>" \
  -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"list_environments","arguments":{}}}'
```

El servidor regional responde en formato event-stream (líneas que empiezan por `data:`); el global responde JSON plano. No hay un comando de una línea igual de simple para el servidor open-source que se haya probado: regístralo y pregunta `list-configured-connections`.

## Lightning Tables

| Síntoma | Causa | Solución |
|---|---|---|
| `FE_TABLE_NOT_AVAILABLE` | La tabla aún se está provisionando | Espera y reintenta |
| `FE_CUSTOMER_NOT_FOUND` | El topic de Kafka se borró y recreó bajo una tabla existente | Borra la tabla y habilítala de nuevo (acto 06, paso 2) |
| `MT_SCHEMA_ERROR ... a required field was added` | El schema recibió un campo requerido | Registra una versión con un campo opcional (nullable) en su lugar (acto 05, paso 2) |
| `QE_UNSUPPORTED_AGGREGATION` | `COUNT(*)` o `GROUP BY` | No soportado: usa `SELECT ... LIMIT` |
| Varias filas para la misma clave | Los datos venían de Datagen (no entendido) | Usa `produce-message` para la demo del upsert (acto 06, paso 6) |
| La tabla no coincide con los datos del topic | El topic tiene JSON plano, no Avro | Recrea el topic y produce con el schema (acto 04) |
