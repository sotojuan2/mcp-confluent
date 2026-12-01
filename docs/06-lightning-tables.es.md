# 06. Acto: Lightning Tables (solo Cloud, ~8 min)

**Escenario:** leer los mismos datos de dos formas: **consumiendo el topic** (open-source) frente a **consultándolos con SQL** en una Lightning Table (MCP del Real-Time Context Engine).

> **Estado de verificación:** ejecutado de extremo a extremo en Cloud (AWS `eu-west-1`, Standard): habilitar la tabla, `listTopics`, `getMetadata`, `queryData` y el upsert funcionan. La documentación consultada sigue sin indicar si la funcionalidad está en preview o GA: confírmalo antes de presentarla.

## Qué es

Una Lightning Table materializa un topic de Kafka en una tabla pensada para búsquedas de baja latencia y se consulta con SQL. Según la documentación, se actualiza en menos de 100 ms desde que el dato llega al topic y no hay que escribir consumers ni gestionar jobs de Flink. Forma parte del *Real-Time Context Engine*, orientado a agentes de IA que necesitan el estado actual.

## Requisitos (por qué el cluster está en AWS)

| Requisito | Detalle |
|---|---|
| Cloud | **Solo AWS.** Por eso el Terraform usa AWS `eu-west-1`. Azure y GCP no aparecen como soportados |
| Cluster | Basic, Standard, Enterprise o Dedicated |
| Topic | Con **schema** registrado (Avro, Protobuf o JSON Schema) |
| Modo append | Por defecto: ingiere todos los registros |
| Modo upsert | Si `cleanup.policy` incluye `compact`: la clave Kafka es la clave primaria, gana la última escritura y un valor nulo borra la clave |
| Consulta | Una **Global API key** (la Cloud API key solo sirve para gestionar, no para consultar) o OAuth |

Importante: este acto reutiliza el topic `demo.orders` y el schema `demo.orders-value` de los actos 04 y 05.

## Paso 1. Preparar el topic en Cloud

El topic `demo.orders` y su schema Avro (con el campo opcional `status`) ya existen de los actos 04 y 05. Compruébalo con el MCP open-source (conexión `cloud`):

> En `cloud`, describe el topic `demo.orders` y lista sus schemas.

Para el modo upsert el topic necesita `cleanup.policy=compact`. Pídelo **antes** de habilitar la tabla (la prueba se hizo en ese orden) con `alter-topic-config` (probado):

> Cambia `cleanup.policy` de `demo.orders` a `compact` en `cloud`.

Si te saltaste los actos 04 y 05, crea los datos ahora:

> Crea el topic `demo.orders` en `cloud` y produce 5 pedidos serializados en Avro con el schema `Order` (`id` long, `amount` double, `created_at` string), con clave igual a su `id`.

Produce siempre **con el schema**: si el topic contiene mensajes JSON planos, la Lightning Table no los entiende. Si pasó, borra y recrea el topic antes (mira la [hoja de ruta](runbook.es.md)).

## Paso 2. Habilitar la Lightning Table

**El MCP open-source no tiene tools para esto** (se comprobó con la v1.6.1: no hay ninguna de Lightning Tables). Se habilita aparte, con una de estas vías:

```bash
ENV_ID=$(terraform -chdir=cloud/terraform output -raw environment_id)
LKC_ID=$(terraform -chdir=cloud/terraform output -raw kafka_cluster_id)
confluent rtce rtce-topic create --cloud aws --region eu-west-1 --topic-name demo.orders --description "demo" \
  --environment "$ENV_ID" --cluster "$LKC_ID" --wait
```

`--description`, `--cloud`, `--region` y `--topic-name` son obligatorios. Con `--wait` vuelve cuando la fase es `ACTIVE` (en la prueba tardó pocos minutos).

O en la consola: Environments, tu cluster, **Lightning Tables**, **Add Lightning Table**. Tarda unos minutos en estar lista.

> Terraform tiene el recurso `confluent_rtce_topic`, pero no está en este repo a propósito: necesita que el topic y su schema ya existan, y en esta demo los crea el agente en directo.

## Paso 3. Crear la Global API key y conectar el MCP

Para consultar hace falta una **Global API key** (la que crea nuestro Terraform es de tipo Cloud y no vale). Esta key se crea a mano, así que Terraform no la borra: el documento 99 lo cubre.

```bash
SA_ID=$(terraform -chdir=cloud/terraform output -raw admin_sa_id)
confluent api-key create --resource global --service-account "$SA_ID" --description "lightning demo"
```

Registra el servidor del Real-Time Context Engine:

```bash
API_KEY=TU_API_KEY
read -s "API_SECRET?Secret: "; echo
AUTH=$(echo -n "$API_KEY:$API_SECRET" | base64 | tr -d '\n')
ENV_ID=$(terraform -chdir=cloud/terraform output -raw environment_id)
LKC_ID=$(terraform -chdir=cloud/terraform output -raw kafka_cluster_id)
ORG_ID=$(confluent organization list -o json | python3 -c "import sys,json; print([o['id'] for o in json.load(sys.stdin) if o.get('is_current')][0])")
claude mcp add --transport http confluent-rtce "https://mcp.eu-west-1.aws.confluent.cloud/mcp/v1/context-engine/organizations/$ORG_ID/environments/$ENV_ID/kafka-clusters/$LKC_ID" --header "Authorization: Basic $AUTH"
```

Sustituye `TU_API_KEY` por la key que mostró la CLI. El `read -s` te pide el secreto sin dejarlo en el historial. Cópialo tal cual, sin comentarios (`#`) en zsh.

También admite OAuth (`--client-id claude-cli`), igual que el MCP gestionado del documento 03.

## Paso 4. Leer los datos de las dos formas

**A. Consumiendo el topic** (open-source):

> Consume los mensajes de `demo.orders` en `cloud` desde el principio.

Tool: `consume-messages`. Devuelve el flujo de mensajes tal cual.

**B. Consultando la Lightning Table** (Real-Time Context Engine):

> ¿Qué tablas hay disponibles en el cluster?

> Describe la tabla `demo.orders`.

> Dame el pedido con `id` 3.

Tools del servidor: `listTopics`, `getMetadata` y `queryData`. La documentación recomienda ese orden. `getMetadata` recibe `topic_name`; `queryData` recibe `topic_name`, `query` y `max_result_rows` (obligatorio, máx. 200). La tabla expone la clave Kafka como columna `key` (bytes) más una columna por campo del schema. El SQL que genera el agente será del estilo:

```sql
SELECT * FROM `demo.orders` WHERE id = 3;
```

Es **solo lectura**: admite `SHOW TABLES`, `DESCRIBE`, y `SELECT` con `WHERE`, `ORDER BY` y `LIMIT`. Los nombres con puntos o guiones van entre backticks y distinguen mayúsculas.

## Paso 5. Upsert: el último valor gana (si compactaste el topic)

> Produce en `demo.orders` otro mensaje serializado en Avro con clave 3, `id` 3 e `amount` 999.

Después repite la consulta del pedido 3. En la prueba, la consulta devolvió **solo la última versión** (`amount` 999) mientras que consumiendo el topic aparecían **ambos** mensajes (31,5 y 999), mientras la compactación no se haya ejecutado.

## Qué decir

- Consumir te da el **flujo**; la Lightning Table te da el **estado actual**, consultable por clave, filtro o rango, sin escribir un consumer.
- Para un agente de IA es cómodo: pregunta en SQL en lugar de recorrer un topic.
- No compares costes ni latencia con un consumer: la documentación no los contrasta y no se ha medido aquí.

## Límites que conviene mencionar

- `queryData` devuelve como máximo **200 filas** por consulta y tiene un timeout de **20 s**. Las API y el MCP comparten el límite de peticiones.
- Sin agregaciones: `COUNT(*)` y `GROUP BY` responden `QE_UNSUPPORTED_AGGREGATION`. Usa `SELECT ... LIMIT`.
- Justo tras habilitarla, las consultas pueden responder `FE_TABLE_NOT_AVAILABLE`: espera. Si borras y recreas el topic de Kafka bajo una tabla existente, borra la tabla y habilítala de nuevo.
- Las consultas desde consola y CLI no funcionan por red privada.
- Hay facturación por uso; la documentación consultada no da cifras.
- Los permisos: sobre el MCP, `DeveloperRead` a nivel de cluster permite listar, describir y consultar. A nivel de topic solo permite consultar. La documentación tiene una pequeña discrepancia entre páginas sobre los roles exactos; confírmalo con su tabla de control de acceso antes de asignarlos (la prueba usó la service account `demo-mcp-admin`).

Siguiente: [07. Acto: Troubleshooting con MCP](07-troubleshooting.es.md)
