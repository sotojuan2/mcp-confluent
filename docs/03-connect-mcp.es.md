# 03. Conectar el MCP a Claude Code

Registraremos **dos** servidores MCP en Claude Code.

## A. MCP open-source (Cloud + Platform)

El servidor siempre se registra con el mismo comando, `npx -y @confluentinc/mcp-confluent --config config.yaml`, y lo que cambia es **qué perfil hay copiado en `mcp/config.yaml`**. Es la forma más corta, y además la que aceptan las organizaciones que limitan los servidores MCP a una lista de comandos exactos (en la del autor, con `-c <ruta>` o `-e` el registro se rechazaba con *not allowed by enterprise policy*). Los secretos no se pasan con `-e`: se exportan en el terminal y el servidor los hereda.

Trabaja desde la carpeta `mcp/`: `--config config.yaml` es una ruta relativa.

### Opción 1: solo Platform (no necesita Cloud ni secretos)

```bash
cd mcp
cp config.platform.yaml config.yaml
claude mcp add confluent -- npx -y @confluentinc/mcp-confluent --config config.yaml
```

### Opción 2: Cloud + Platform

Requiere haber completado el documento 02 (`mcp/secrets.env`).

```bash
cd mcp
cp config.admin.yaml config.yaml
set -a; source ./secrets.env; set +a      # exporta las variables en este terminal
claude mcp add confluent -- npx -y @confluentinc/mcp-confluent --config config.yaml
```

> Las variables sustituyen los `${VAR}` del YAML. Si falta alguna sin valor por defecto, el servidor falla al arrancar. Verificado: el servidor las lee del entorno sin necesidad de `-e`.

**Arranca Claude Code desde ese mismo terminal y desde `mcp/`** (ejecuta `claude`), para que herede las variables y encuentre `config.yaml`. Si lo abres desde otro sitio, el servidor no verá `cloud`. Comprueba con `/mcp`.

> Probado con `@confluentinc/mcp-confluent` **1.6.1** (la última publicada en ese momento). Los números de tools de esta guía salen de esa versión. Al fijarla como `@confluentinc/mcp-confluent@1.6.1`, `npx` se quedó colgado en el entorno del autor, así que los comandos van sin fijar.

### Comprobar

Pregunta al agente:

> Lista las conexiones configuradas y qué tools tiene cada una.

Esperado con la opción 1 (verificado): una conexión `platform` con **12 tools**. Con la opción 2 (también verificada), además una conexión `cloud` con 43 tools. Si algo falla, revisa `mcp/secrets.env`.

> `npx @confluentinc/mcp-confluent --list-tools` **no** sirve para esto: lista todas las tools, estén o no activas en tus conexiones. Usa siempre la pregunta al agente (`list-configured-connections`).

## B. MCP gestionado de Confluent Cloud

Lo aloja Confluent. Hay dos servidores: **global** (entornos, clusters, conectores, métricas) y **regional** (topics, schemas, Flink). Necesitas el **ID de tu organización** y la región.

### Con OAuth (inicias sesión con tu usuario)

```bash
claude mcp add --transport http --client-id claude-cli confluent-mcp-global \
  "https://api.confluent.cloud/mcp/v1"

claude mcp add --transport http --client-id claude-cli confluent-mcp-regional \
  "https://mcp.eu-west-1.aws.confluent.cloud/mcp/v1/organizations/<ORG_ID>"
```

Dentro de Claude Code escribe `/mcp`, elige cada servidor y pulsa **Authenticate**. Se abre el navegador. Actúas con **tus** permisos RBAC.

Usa exactamente el nombre `confluent-mcp-global`: los actos [07](07-troubleshooting.es.md) y [08](08-security.es.md) lo dan por registrado así. Se probó el OAuth con el global desde Claude Code (captura del autor en el acto 07).

### Con API key (para el rol de solo lectura)

La credencial va en la cabecera `Authorization: Basic` con `clave:secreto` en base64:

```bash
echo -n '<api_key>:<api_secret>' | base64
```

```bash
claude mcp add --transport http confluent-mcp-readonly \
  "https://api.confluent.cloud/mcp/v1" \
  --header "Authorization: Basic <valor_base64>"
```

Ojo con qué clave sirve para qué servidor (según la documentación de Confluent):

| Clave | Servidor global | Servidor regional |
|---|---|---|
| Global API key (recomendada) | Sí | Sí (probado) |
| Cloud API key (la que crea nuestro Terraform para `readonly`) | Sí (probado) | No (probado: 404) |
| Flink API key | No | Sí |

Con la Cloud API key del `demo-mcp-readonly` solo llegas al servidor **global**. Para el regional con permisos limitados, o creas una Global API key para ese service account en la consola, o inicias sesión por OAuth con un usuario de rol limitado.

### Cosas que conviene saber

- Es casi todo de **solo lectura**. Solo modifican `restart_connector`, `update_connector_config`, `create_flink_statement` y `delete_flink_statement`.
- **No** gestiona usuarios, service accounts, API keys, ACLs ni role bindings.
- La documentación no indica si está en preview o GA ni la lista completa de regiones. Confírmalo antes de prometer nada.
- Nombres de tools del gestionado (con guion bajo): `list_environments`, `list_clusters`, `list_kafka_topics`, `describe_kafka_topic`, `consume_kafka_messages`, `list_schema_subjects`, `read_schema_subject`... Distintos de los del open-source (con guion medio).

Siguiente: [04. Acto: Broker](04-broker.es.md)
