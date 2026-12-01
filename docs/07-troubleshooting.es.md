# 07. Acto: Troubleshooting con MCP (~10 min)

**Servidores:** MCP gestionado global (escenario A: conector) y MCP open-source + MCP gestionado (escenario B: lag). **Idea central:** el agente diagnostica, tú decides y arreglas.

> **Requiere el acto [02](02-cloud-terraform.es.md) aplicado:** el topic, el conector, las service accounts y las ACLs ya existen tras `terraform apply`. No depende de los actos 04 a 06 (usa otro topic).
>
> **Estado de verificación:** los dos escenarios se ejecutaron contra Confluent Cloud AWS `eu-west-1` (conector por Terraform, rotura y restauración de ACLs, consumer en Docker, lag con las dos tools). La captura de Claude Code del escenario A es del autor. Marcado como *no probado* lo que no se ejecutó.

## Paso 0. Preparar

Mira lo que creó Terraform:

```bash
terraform -chdir=cloud/terraform output demo_connector_name demo_topic consumer_group_id
```

Arranca el consumer (contenedor Docker `jsoto-demo-consumer`) y comprueba que llegan datos:

```bash
scripts/consumer.sh start
scripts/consumer.sh logs --once
```

Cada línea es `clave<TAB>valor` en Avro: `id` del 1 al 10, `amount` entre 5 y 500 y `created_at` 2026-11-26 o 2026-11-27. El Datagen genera unos 2 mensajes por segundo (~120 por minuto). (`max.interval=1000` es el intervalo **máximo** entre registros, no «uno por segundo».)

Cada identidad tiene su permiso mínimo:

| Service account | Permisos |
|---|---|
| `JSOTO-demo-connector` | WRITE y DESCRIBE sobre el topic `demo.datagen-orders` (las 2 que se revocan en el escenario A), DESCRIBE sobre el cluster y `ResourceOwner` sobre el subject `demo.datagen-orders-value` |
| `JSOTO-demo-consumer` | READ sobre el topic, READ sobre los grupos con prefijo `JSOTO-demo-consumer` y `DeveloperRead` sobre el subject. Tiene sus propias API keys de Kafka y de Schema Registry |

> Las credenciales del consumer las lee el script de `terraform output` y quedan visibles con `docker inspect jsoto-demo-consumer`. Es una demo: no lo uses así en producción.

## Paso 1. Estado sano

Con el MCP gestionado global (`confluent-mcp-global`, documento [03](03-connect-mcp.es.md)):

> Lista los conectores del cluster y su estado.

Tool: `list_connectors`. Esperado: `JSOTO-datagen-orders` en `RUNNING` y, si lo tienes, `sample_data` (el lanzador de la consola, JSON Schema, topic `sample_data_stock_trades`) también en `RUNNING`.

## Escenario A. El conector falla por falta de permisos

**a) Rómpelo.** Revoca las 2 ACLs del topic (WRITE y DESCRIBE):

```bash
terraform -chdir=cloud/terraform apply -var connector_access=false
```

Terraform destruye 2 ACLs. El conector pasa a `FAILED` en unos 50 s (medido).

**b) Pregunta al agente:**

> Mira de nuevo los conectores y dime si alguno está fallando.

Ejemplo real, de una captura de Claude Code del autor (transcrita):

```
> Mira de nuevo los conectores y dime si alguno está fallando?

Called confluent-mcp-global

Sí, uno está fallando: JSOTO-datagen-orders. El otro, sample_data, sigue en RUNNING.

| Conector              | Estado  | Tarea 0                |
|-----------------------|---------|------------------------|
| JSOTO-datagen-orders  | FAILED  | USER_ACTIONABLE_ERROR  |
| sample_data           | RUNNING | RUNNING                |

Causa del fallo. El conector no tiene permiso de escritura sobre el topic
demo.datagen-orders. La traza dice:
kafka.topic: Missing write permission on topic(s) "demo.datagen-orders".
Es un problema de ACLs, no del conector en sí.

Datos del conector: es un DatagenSource con formato AVRO que genera pedidos
(id, amount, created_at). Usa la service account sa-6oxorn8.

Cuenta distinta: sample_data usa otra service account, sa-6oxo016, y sí puede
escribir en su topic.

Cómo arreglarlo. Hay que dar a sa-6oxorn8 permiso WRITE (y DESCRIBE) sobre el
topic demo.datagen-orders. Se puede hacer con una ACL en la consola, con la CLI
(confluent kafka acl create) o con Terraform. Si el topic no existe todavía, hay
que crearlo o conceder el permiso con prefijo. Después hay que reiniciar el
conector.

Puedo consultar get_connector_fix_recommendations para ver qué recomienda
Confluent. Cuando las ACLs estén aplicadas, puedo reiniciar el conector con
restart_connector, pero antes necesito tu confirmación.
```

Punto para el público: el agente **propone** el arreglo y la tool que modifica (`restart_connector`), pero **pide confirmación** antes de ejecutarla.

**c) Profundiza:**

> ¿Por qué falla JSOTO-datagen-orders? Dame el resumen de errores, los logs y las recomendaciones.

Tools: `get_connector_status`, `get_connector_error_summary`, `get_connector_logs`, `get_connector_fix_recommendations`. Salida real verificada:

- `get_connector_status`: `connector.state` `FAILED`, tarea 0 `USER_ACTIONABLE_ERROR` y la traza: «The connector is not authorized to write to the designated topic. Please make sure the Kafka API key has write topic ACL enabled. … kafka.topic: Missing write permission on topic(s) "demo.datagen-orders".»
- `get_connector_logs` (nivel `ERROR` por defecto): «Task threw an uncaught and unrecoverable exception … Unrecoverable exception from producer send callback». Es el stacktrace de Connect y **no nombra el topic**: el status y el resumen de errores son más útiles que los logs.
- `get_connector_fix_recommendations`: 4 recomendaciones (dar WRITE a la service account `sa-…`, comprobar `kafka.auth.mode`, comprobar el nombre del topic, crear el topic si no existe).

Nota: `list_connectors` **no** trae la traza; hay que llamar a `get_connector_status` o `get_connector_error_summary`.

**d) Arréglalo (tú).** Restaura las ACLs:

```bash
terraform -chdir=cloud/terraform apply
```

**Espera ~1 min** a que las ACLs se propaguen y entonces pide:

> Reinicia el conector JSOTO-datagen-orders.

Tool: `restart_connector`. Requiere una identidad con permiso: con la de solo lectura del [acto 08](08-security.es.md) respondería `FORBIDDEN`.

Lo que se vio al probarlo:

- Reiniciar a los 20 s del `apply` **no bastó**: siguió `FAILED`.
- Un segundo reinicio ~2 min después dejó el conector en `RUNNING` en unos 15 s.
- `restart_requested: true` solo significa «aceptado»: confirma con `get_connector_status`.
- La tarea no se recupera sola al restaurar las ACLs: hace falta el reinicio.

## Escenario B. El consumer se para y sube el lag

**a) Páralo:**

```bash
scripts/consumer.sh stop
```

`stop` solo para el contenedor; el offset del grupo se conserva en Cloud. Espera 1-2 min: el Datagen sigue escribiendo.

**b) Con el MCP open-source** (conexión `cloud`, en vivo contra el broker):

> En `cloud`, ¿qué consumer groups hay y tienen lag?

Tools: `list-consumer-groups` (el grupo `JSOTO-demo-consumer` sale `Empty`), `describe-consumer-group` («is Empty with 0 member(s)») y `get-consumer-group-lag` («has 212 message(s) of lag across 1 topic(s)», visto a los ~100 s). La respuesta es inmediata.

**c) Con el MCP gestionado** (telemetría):

> Consulta la métrica consumer_lag_offsets del grupo JSOTO-demo-consumer en los últimos 30 minutos y dime si el lag sube.

Tools: `list_metrics` (para localizarla) y `query_metrics` con estos argumentos: `metric` `io.confluent.kafka.server/consumer_lag_offsets`, `cluster_id`, `consumer_group_id`, `group_by` `["metric.consumer_group_id","metric.topic"]`, `interval` `PT30M/now` y `granularity` `PT1M`.

Serie real verificada, parando el consumer a las 15:08:

| Hora | Lag |
|---|---|
| 15:07 | 0 |
| 15:08 | 3 |
| 15:09 | 76 |
| 15:10 | 200 |
| 15:11 | 323 |
| 15:12 | 439 |

Son ~120 mensajes por minuto, con **2-3 min de retraso** de la telemetría. Con el consumer activo el lag era 0.

Contrasta las dos: el open-source es **en vivo**; la telemetría es la que mostraría un dashboard o una alerta, y llega con retraso.

Notas:

- La métrica solo trae puntos mientras el grupo existe: si el consumer nunca arrancó, devuelve `{"data":[]}`.
- La API REST de telemetría es `https://api.telemetry.confluent.cloud/v2/metrics/cloud/query` (la URL `.com` de la documentación es la de docs).
- La Cloud API key del service account admin puede consultar métricas. Para una identidad nueva con mínimo privilegio, la documentación cita el rol `MetricsViewer` (no probado).

**d) Arréglalo.**

```bash
scripts/consumer.sh start
```

Aproximadamente 1 min después, `get-consumer-group-lag` dio 7 mensajes, con el grupo `Stable` y 1 miembro. El consumer se recupera solo, **sin intervención de Terraform**.

## ¿Hay alguien leyendo? (solo con métricas)

El lag sube, pero es la señal **más lenta**. Para saber si hay un consumer leyendo, sin mirar Docker ni el broker, el MCP gestionado tiene otras tres métricas. Pide al agente:

> Con las métricas del cluster, dime si alguien está leyendo `demo.datagen-orders`: compara los registros producidos con los entregados a consumers, y las conexiones de la service account del consumer, en los últimos 10 minutos.

Tool: `query_metrics` con `cluster_id`, `interval` `PT10M/now`, `granularity` `PT1M` y estas métricas:

| Métrica | `group_by` | Qué dice |
|---|---|---|
| `io.confluent.kafka.server/received_records` | `["metric.topic"]` | Lo que el conector **produce** (~110-127 por minuto) |
| `io.confluent.kafka.server/sent_records` | `["metric.topic"]` | Lo que se **entrega a consumers** |
| `io.confluent.kafka.server/active_connection_count` | `["metric.principal_id"]` | Conexiones abiertas por cada service account (la del consumer es `consumer_sa_id`) |
| `io.confluent.kafka.server/consumer_lag_offsets` | `["metric.consumer_group_status","metric.consumer_group_member_id"]` | Quién es el miembro del grupo |

Serie real, parando el consumer a las ~12:15 y volviéndolo a arrancar a las ~12:20 (UTC):

| Minuto | Producidos | Entregados | Conexiones del consumer | Miembro del grupo |
|---|---|---|---|---|
| 12:14 | 122 | 114 | 3 | `console-consumer-…` |
| 12:15 | 124 | 30 | 0 | `NONE` |
| 12:16 a 12:19 | 107 a 127 | **0** | **0** | `NONE` |
| 12:20 | 123 | 167 | 3 | |
| 12:21 | 125 | **638** | 5 | |

Cómo leerlo:

| Señal | Hay consumer leyendo | No hay |
|---|---|---|
| Entregados frente a producidos | Parecidos | Entregados en **0** |
| Conexiones de la service account del consumer | Mayor que 0 | **0** |
| Miembro del grupo en `consumer_lag_offsets` | Un ID real (`console-consumer-…`) | `NONE` |
| Lag | Estable | Sube ~120 por minuto |

El 638 es el consumer vaciando la cola acumulada mientras estuvo parado, más lo nuevo. Cuando entregados vuelve a igualar a producidos, está al día.

Notas:

- `sent_records` es **por topic**, no por grupo: no distingue entre varios consumers del mismo topic. Para eso usa `consumer_lag_offsets` con `consumer_group_id`.
- En la prueba, `sent_records` y las conexiones ya llegaban hasta el minuto actual mientras `consumer_lag_offsets` seguía unos minutos por detrás. Para detectar «hay alguien leyendo» no esperes al lag. Es una sola observación, no una medición del retraso de cada métrica.
- El último minuto siempre es **parcial**: un valor bajo en el minuto en curso no es una bajada. Se corrige al cerrarse.
- Con el grupo vacío, `consumer_lag_offsets` etiqueta al miembro como `NONE`.

## Qué decir

- **Permisos mínimos por componente:** el conector y el consumer tienen cada uno solo lo que necesitan, y por eso un permiso que falta rompe exactamente una cosa.
- El error de ACL se ve en el MCP con la **causa concreta** (`Missing write permission on topic(s)`), no solo «FAILED».
- El agente **propone, pero no ejecuta** lo que modifica sin tu confirmación. Y tú arreglas en Terraform, que es la fuente de verdad.
- Lag: la tool del open-source es **en vivo**; la métrica es **telemetría con retraso**.

## Tools usadas

| Tool | MCP | Escenario |
|---|---|---|
| `list_connectors` | Gestionado global | Paso 1, A |
| `get_connector_status` | Gestionado global | A |
| `get_connector_error_summary` | Gestionado global | A |
| `get_connector_logs` | Gestionado global | A |
| `get_connector_fix_recommendations` | Gestionado global | A |
| `restart_connector` | Gestionado global | A |
| `list_metrics`, `query_metrics` | Gestionado global | B, ¿Hay alguien leyendo? |
| `list-consumer-groups` | Open-source | B |
| `describe-consumer-group` | Open-source | B |
| `get-consumer-group-lag` | Open-source | B |

Los argumentos del gestionado van en `snake_case` (`environment_id`, `kafka_cluster_id`, `connector_name`); los del open-source, en `camelCase` y con `connectionId`.

Siguiente: [08. Acto: Seguridad](08-security.es.md)
