# 08. Acto: Seguridad (~8 min)

**Servidores:** ambos. **Idea central:** hay dos modelos de control, y conviene saber cuál usas.

| | MCP open-source | MCP gestionado |
|---|---|---|
| Quién limita | **Tú**, en la config del MCP | **Confluent**, según el RBAC de la identidad |
| Credenciales | API keys en tu máquina | OAuth con tu usuario (o API key) |
| Auditoría | La que tengas tú | Cada llamada se registra como `mcp.tools/call.<tool>` |

> **Estado de verificación:** A, B y C probados. Con `read_only` la conexión Platform queda con 7 tools y Cloud con 27; `delete-topics` responde *Tool not found*; `explain-disabled-tools` lista cada tool bloqueada y el motivo; `--block-tools` bloquea solo esas y deja `produce-message`. En el servidor gestionado, la cuenta de solo lectura recibe `FORBIDDEN` al llamar a `restart_connector`. OAuth con el servidor global desde Claude Code lo probó el autor (acto 07). Sin probar: dónde se lee el log de auditoría.

## A. Modo solo lectura (open-source)

Cambia el perfil activo por el de solo lectura. El servidor ya está registrado (documento 03) y el comando es el mismo: solo cambia el fichero.

```bash
cd mcp
cp config.readonly.yaml config.yaml
```

Reinicia Claude Code (desde `mcp/`, con las variables exportadas) y pregunta:

> Lista las conexiones configuradas y qué tools tiene cada una.

Con `read_only: true`, las tools que modifican estado se desactivan. Ahora prueba:

> Borra el topic `demo.orders` en `platform`.

El agente no debería poder. Pregúntale por qué:

> ¿Por qué no puedes borrar topics?

Tool: `explain-disabled-tools`. Que el propio agente explique el bloqueo es el momento más visual del acto.

## B. Filtrar tools concretas

En lugar de bloquear todo, bloquea solo lo destructivo:

```bash
cd mcp
cp config.admin.yaml config.yaml
claude mcp remove confluent
claude mcp add confluent -- npx -y @confluentinc/mcp-confluent --config config.yaml --block-tools delete-topics,delete-schema
```

`--allow-tools` hace lo contrario: lista blanca. Se aplica antes que `--block-tools`.

> Si tu organización limita los servidores MCP a comandos exactos, este registro con `--block-tools` **se rechazará** (no es ninguna de las formas permitidas). Es una limitación de esa política, no del servidor: `--block-tools` se probó por stdio. En ese caso, haz esta parte A con el modo solo lectura y cuéntala en voz alta.

## C. RBAC con el MCP gestionado

Registra el servidor por OAuth (documento 03; `confluent-mcp-global` para el global, `confluent-mcp-regional` para el regional) y actúa como tú:

> Lista mis entornos y clusters.

> Lista los topics del cluster de la demo y describe `demo.orders`.

Y la prueba clave: usa una identidad con **menos permisos**, la service account `demo-mcp-readonly` (roles `DeveloperRead` sobre topics y subjects, `DataDiscovery` sobre el entorno). Su Cloud API key de Terraform llega al servidor **global**. Para el **regional** necesita una Global API key, creada a mano:

```bash
confluent api-key create --resource global --service-account <id_de_demo-mcp-readonly> --description "readonly global"
echo -n '<api_key>:<api_secret>' | base64
claude mcp add --transport http confluent-mcp-readonly-regional \
  "https://mcp.eu-west-1.aws.confluent.cloud/mcp/v1/organizations/<ORG_ID>" \
  --header "Authorization: Basic <valor_base64>"
```

Lo que se verificó con esa identidad:

- **La lista de tools es la misma para todos.** La cuenta de solo lectura también ve `restart_connector`; el permiso se comprueba **al llamarla**, no al listar.
- **Llamarla se rechaza:** `restart_connector` responde `FORBIDDEN: insufficient permissions` para la cuenta de solo lectura, mientras que la cuenta admin pasa esa comprobación.
- **Leer funciona** en el servidor regional: `list_kafka_topics`, `describe_kafka_topic`, `list_schema_subjects` y `consume_kafka_messages`.

Pruébalo con el agente conectado como solo lectura:

> Reinicia el conector `<nombre de un conector existente>`.

Lo intentará y recibirá el error de permisos. Eso lo distingue de `read_only`, donde la tool ni siquiera existe.

> El acceso depende de la **credencial**, no del endpoint. OAuth con Claude Code funcionó con el servidor global (acto 07).

Acciones que sí cambian cosas en el servidor gestionado: `restart_connector`, `update_connector_config`, `create_flink_statement` y `delete_flink_statement`. La documentación recomienda **desactivar el auto-approve** en el cliente para ellas.

## D. Auditoría

La documentación del gestionado indica que cada llamada queda registrada con el método `mcp.tools/call.<nombre_de_tool>`. Dónde consultarla en tu organización no se ha verificado aquí: confírmalo en la documentación de audit logs de Confluent Cloud antes de la demo, y prepara una captura.

## Una advertencia honesta

Con el open-source, `read_only` y `--block-tools` **protegen solo frente a este agente**. Las credenciales siguen en tu `secrets.env`, y el broker de Platform de esta demo no tiene autenticación: cualquier otro cliente podría borrar topics. Para un control real hace falta RBAC o ACLs en el propio cluster, que es lo que ofrece el gestionado y lo que **este MCP no puede configurar** (ver documento 09).

Siguiente: [09. Cierre y límites](09-wrapup-limits.es.md)
