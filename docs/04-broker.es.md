# 04. Acto: Broker (~8 min)

**Servidor:** MCP open-source. **Objetivo:** que el público vea el mismo flujo en **Platform** y en **Cloud**, con un único agente.

> **Antes de empezar:** abre Control Center en http://localhost:9021 (Topics) en otra ventana para ver cómo aparecen los cambios.
>
> **Estado de verificación:** todos los prompts se ejecutaron en Platform y Cloud (por stdio) y funcionan. El agente deja un consumer group `Empty` llamado `mcp-confluent-<uuid>` tras cada consume.

> **Los actos están encadenados.** A partir de aquí **todo es Avro**. Este acto crea el topic `demo.orders` y registra el schema `demo.orders-value`. Los actos 05 y 06 reutilizan ambos, así que **no los borres** al final de este acto. Si ensayas y quieres empezar de cero, usa el reinicio de la [hoja de ruta](runbook.es.md).

## 0. Presentar las conexiones

> Lista las conexiones configuradas y qué tools tiene cada una.

Mensaje clave: un solo MCP, dos conexiones. Platform tiene **12 tools**; Cloud tiene más (43 en la versión probada) porque expone además la API de gestión de Cloud.

## 1. Descubrimiento (solo Cloud)

> En la conexión `cloud`, ¿qué entornos y clusters tengo?

Tools: `list-environments`, `list-clusters`.

## 2. Mismo flujo en Platform y Cloud

**Cómo se hace todo esto:** no hay UI ni CLI de por medio. Escribes el prompt en Claude Code y el agente elige y llama a la tool del MCP (la tool y sus argumentos aparecen en el terminal). Control Center y el `curl` solo sirven para **verificar** lo que hizo.

Repite cada prompt cambiando `platform` por `cloud`.

1. > En la conexión `platform`, lista los topics.
   Tool: `list-topics`.

2. > En `platform`, crea el topic `demo.orders` con 3 particiones.
   Tool: `create-topics`. **Enséñalo aparecer en Control Center.**

3. > En `platform`, registra en Schema Registry el subject `demo.orders-value` con este schema Avro:
   ```json
   {"type":"record","name":"Order","fields":[
     {"name":"id","type":"long"},
     {"name":"amount","type":"double"},
     {"name":"created_at","type":"string"}]}
   ```
   Tool: `create-schema` (argumentos: `subject`, `schemaType` AVRO, `schema`). Respuesta esperada (verificada): `Successfully registered schema for subject "demo.orders-value". Schema ID: 1, version: 1`. En Cloud el ID empieza en `100001`.
   **Comprueba que se registró** antes de seguir: `curl -s http://localhost:8081/subjects` debe devolver `["demo.orders-value"]`. En Cloud lo ves en la consola o con `list-schemas`.

4. > En `platform`, produce 5 pedidos en `demo.orders` serializados en Avro con Schema Registry, usando el schema ya registrado de `demo.orders-value`. Usa `id` del 1 al 5, `amount` = id × 10.5 y `created_at` con la fecha de hoy. El `id` es la clave del mensaje.
   Tool: `produce-message` (con `useSchemaRegistry: true` y `schemaType: AVRO`). Reutiliza el schema del paso 3 (verificado: no hace falta repetirlo). Si el agente no usa Schema Registry, el mensaje se escribe igualmente sin error y sin schema: repite el prompt pidiéndolo explícitamente.

5. > Consume los mensajes de `demo.orders` desde el principio.
   Tool: `consume-messages`. Los valores vuelven **ya deserializados** de Avro.

6. > ¿Cuántos mensajes hay en cada partición de `demo.orders`?
   Tool: `get-partition-offsets`.

7. > ¿Qué consumer groups hay y cuál tiene más lag?
   Tools: `list-consumer-groups`, `describe-consumer-group`, `get-consumer-group-lag`. El consumo del paso 4 deja un grupo `Empty` `mcp-confluent-<uuid>` (sin miembros, así que no hay lag que mostrar); en Platform aparecen además los de Control Center.

## 3. Solo Cloud: configuración del topic

> En `cloud`, muéstrame la configuración de `demo.orders` y cambia la retención a 3 días.

Tools: `get-topic-config`, `alter-topic-config`. **No existen en Platform**: aprovecha para decirlo.

## Qué decir

- Platform solo cubre topics, produce/consume, consumer groups y schemas.
- Todo lo demás (configuración de topics, conectores, métricas, facturación, etiquetas) es **solo Cloud**.
- El agente elige la tool; tú solo describes lo que quieres.

Siguiente: [05. Acto: Schema Registry](05-schema-registry.es.md)
