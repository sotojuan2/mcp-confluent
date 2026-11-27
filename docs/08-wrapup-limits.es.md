# 08. Cierre y límites (~3 min)

## Lo que has visto

- **Un agente, dos mundos:** el mismo flujo de broker y schemas contra Platform y Cloud.
- **Dos servidores, dos fortalezas:** el open-source opera (crea, produce, registra); el gestionado observa con el RBAC de tu identidad.
- **Seguridad en capas:** `read_only` y filtrado de tools en tu lado; RBAC y auditoría en el de Confluent.

## Lo que el MCP no hace (y conviene decir tú primero)

| Tema | Estado |
|---|---|
| Usuarios, service accounts, API keys | **Sin tools** en ninguno de los dos servidores |
| ACLs y role bindings | **Sin tools** en ninguno de los dos |
| Platform | Cobertura parcial: topics, produce/consume, consumer groups y schemas (12 tools) |
| Configuración de topic, conectores, métricas, billing, tags | Solo Cloud |
| Servidor gestionado | Casi todo de solo lectura. No crea topics ni schemas, no hay Tableflow |
| Servidor gestionado con Platform | No funciona con Confluent Platform local |

## Para la parte de usuarios: la CLI

Como el MCP no lo cubre, enseña la CLI como complemento:

```bash
confluent iam user list
confluent iam service-account list
confluent iam rbac role-binding list --current-user
```

Muestra el resultado y plantéalo como hueco claro: es donde un MCP futuro o un agente con acceso a la CLI aportaría valor. Los comandos exactos pueden variar según tu versión de la CLI; compruébalos con `confluent iam --help` antes de la demo.

## Fuera de alcance en esta demo

Flink y Tableflow. Existen en el open-source y (solo Flink) en el gestionado; se dejaron fuera a propósito.

## Mensaje final

Un MCP no sustituye al control de acceso del cluster: lo **usa**. Elige el servidor según el riesgo que quieras asumir.

Siguiente: [99. Limpieza](99-cleanup.es.md)
