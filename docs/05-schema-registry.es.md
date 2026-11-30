# 05. Acto: Schema Registry (~6 min)

**Servidor:** MCP open-source (Platform y Cloud). **Objetivo:** gobierno del dato con schemas y, en Cloud, etiquetas.

> **Estado de verificación:** ejecutado en Platform y Cloud (por stdio): listar, evolucionar con un campo opcional, producir con la versión nueva y las etiquetas funcionan. Los IDs de schema difieren: empiezan en `1` en Platform y en `100001` en Cloud.

> **Acto encadenado:** parte del topic y del schema que dejó el acto 04. Si te saltaste el 04, ejecútalo primero (o sus pasos 2.2, 2.3 y 2.4).

## 1. Estado inicial

> En `platform`, lista los schemas registrados.

Tool: `list-schemas`. Debe aparecer `demo.orders-value`: **lo registraste en el paso 2.3 del acto 04** con `create-schema`, y `produce-message` lo reutilizó en el 2.4 al serializar en Avro.

Compruébalo en Control Center, o con:

```bash
curl -s http://localhost:8081/subjects     # esperado: ["demo.orders-value"]
```

> **Si devuelve `[]`:** el acto 04 no se hizo en `platform` (el topic `demo.orders` no existe allí) o se saltó el paso 2.3. Vuelve al paso 2.3 del acto 04.

## 2. Evolucionar el schema

> En `platform`, registra una nueva versión de `demo.orders-value` añadiendo un campo opcional `status` (string nullable, por defecto null).

Tool: `create-schema`. El campo Avro es:

```json
{"name": "status", "type": ["null", "string"], "default": null}
```

> **Tiene que ser un campo opcional.** En la prueba en Cloud, añadir `status` como campo requerido (incluso con valor por defecto) hizo que la Lightning Table del acto 06 rechazara el schema con `MT_SCHEMA_ERROR`. Registrar uno nullable lo arregló. Así que este paso también prepara el acto 06.

## 3. Producir con la versión nueva

> Produce un pedido más en `demo.orders` con id 6, importe 60 y status PAID, serializado en Avro **con el schema nuevo** (`id`, `amount`, `created_at` y el `status` nullable).

Tool: `produce-message`. **Detalla el schema nuevo en el prompt.** En la prueba, un `produce-message` sin schema explícito siguió usando la versión *anterior* que el servidor tenía en caché y **descartó `status` sin avisar** (sin error). Con el schema indicado explícitamente el campo se conservó. Reiniciar el MCP también lo limpia. Para un campo nullable el agente debe enviar el valor tal cual (`"PAID"`); envuelto como `{"string": "PAID"}` se rechazó en la prueba. Si el agente da error, pídele que reintente sin envolverlo.

## 4. Repetir en Cloud

Haz lo mismo en la conexión `cloud` (pasos 1, 2 y 3). Los IDs de schema de Cloud son distintos de los de Platform: dilo, enseña que cada registry es independiente.

## 5. Solo Cloud: etiquetas y descubrimiento

> En `cloud`, crea la etiqueta `PII` y asígnala al topic `demo.orders`. Después dime qué topics tienen la etiqueta `PII`.

Tools: `create-topic-tags`, `add-tags-to-topic`, `search-topics-by-tag`. Buen puente hacia el gobierno del dato.

## No borres el schema

La tool `delete-schema` existe: sin `version`, borra **todas** las versiones. Aquí no la usamos porque el acto 06 necesita el schema. Menciónala como ejemplo de por qué existe el acto 08.

## Qué decir

- Schema Registry es la parte más "gobernable" de la demo: lo que el agente registra queda auditado en el propio registro.
- En el MCP **gestionado** solo hay lectura de schemas (`list_schema_subjects`, `read_schema_subject`). Enlaza con los actos siguientes.

Siguiente: [06. Acto: Lightning Tables](06-lightning-tables.es.md)
