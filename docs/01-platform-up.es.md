# 01. Levantar Confluent Platform

Un broker en modo KRaft (sin ZooKeeper), Schema Registry y Control Center, todo **sin autenticación** para que el ejemplo sea claro.

## Paso 1. Arrancar

```bash
cd platform
docker compose up -d
```

La primera vez descarga varias imágenes (unos GB). Tarda unos minutos.

## Paso 2. Comprobar

```bash
docker compose ps -a
```

Deberías ver `broker`, `schema-registry`, `prometheus`, `alertmanager` y `control-center` en `Up`, y `config-init` en `Exited (0)`. Ese último es normal: copia la configuración por defecto de Prometheus una sola vez y termina.

```bash
curl -s http://localhost:8081/subjects        # Schema Registry -> []
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:9021/   # Control Center -> 200
```

Abre **http://localhost:9021** en el navegador. Es la vista que enseñarás en pantalla mientras el agente actúa.

## Por qué existe `config-init`

La imagen de Prometheus trae su configuración en `/etc/confluent-control-center`. Si montas una carpeta vacía en `/mnt/config`, esos ficheros quedan ocultos y Prometheus, Alertmanager y Control Center no arrancan. `config-init` los copia antes. Si ves errores `no such file or directory ... generated.yml`, borra `platform/vol/` y repite el paso 1.

## Qué ofrece el MCP contra Platform

Con solo Kafka y Schema Registry configurados se activan **12 tools** (verificado):

`list-topics`, `create-topics`, `delete-topics`, `produce-message`, `consume-messages`, `get-partition-offsets`, `list-consumer-groups`, `describe-consumer-group`, `get-consumer-group-lag`, `list-schemas`, `create-schema`, `delete-schema`.

No están `get-topic-config` ni `alter-topic-config`: son solo de Cloud.

## Extensión: Platform con autenticación (opcional)

El MCP también se conecta a un broker con SASL. **Esta variante no se ha probado en este repo**; úsala como punto de partida.

1. En el broker, define un listener `SASL_PLAINTEXT` con mecanismo `PLAIN` y un usuario para el MCP. El repo de `mcp-confluent` incluye un ejemplo de broker con SASL en `docker-compose.cp-test.yml` que puedes tomar como modelo.
2. En la conexión `platform` del YAML añade las credenciales y fuerza el protocolo (por defecto el cliente usa `sasl_ssl`):

```yaml
    kafka:
      bootstrap_servers: localhost:9092
      auth:
        type: api_key
        key: ${PLATFORM_KAFKA_USER}
        secret: ${PLATFORM_KAFKA_PASSWORD}
      extra_properties:
        security.protocol: SASL_PLAINTEXT
        sasl.mechanisms: PLAIN
```

Para mTLS o una CA interna, usa `extra_properties` y la variable de entorno `NODE_EXTRA_CA_CERTS`.

Siguiente: [02. Cloud con Terraform](02-cloud-terraform.es.md). Si solo quieres probar Platform, salta al [03](03-connect-mcp.es.md) y usa `config.platform.yaml`.
