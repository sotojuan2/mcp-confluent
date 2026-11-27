# 01. Bring Confluent Platform up

One broker in KRaft mode (no ZooKeeper), Schema Registry and Control Center, all **without authentication** to keep the example clear.

## Step 1. Start

```bash
cd platform
docker compose up -d
```

The first run pulls several images (a few GB). Allow a few minutes.

## Step 2. Check

```bash
docker compose ps -a
```

You should see `broker`, `schema-registry`, `prometheus`, `alertmanager` and `control-center` as `Up`, and `config-init` as `Exited (0)`. That last one is expected: it copies Prometheus' default configuration once and ends.

```bash
curl -s http://localhost:8081/subjects        # Schema Registry -> []
curl -s -o /dev/null -w "%{http_code}\n" http://localhost:9021/   # Control Center -> 200
```

Open **http://localhost:9021** in the browser. This is the view you show on screen while the agent acts.

## Why `config-init` exists

The Prometheus image ships its configuration in `/etc/confluent-control-center`. Mounting an empty folder on `/mnt/config` hides those files, and Prometheus, Alertmanager and Control Center fail to start. `config-init` copies them first. If you see `no such file or directory ... generated.yml` errors, delete `platform/vol/` and repeat step 1.

## What the MCP offers against Platform

With only Kafka and Schema Registry configured, **12 tools** are enabled (verified):

`list-topics`, `create-topics`, `delete-topics`, `produce-message`, `consume-messages`, `get-partition-offsets`, `list-consumer-groups`, `describe-consumer-group`, `get-consumer-group-lag`, `list-schemas`, `create-schema`, `delete-schema`.

`get-topic-config` and `alter-topic-config` are not there: they are Cloud-only.

## Extension: Platform with authentication (optional)

The MCP can also connect to a broker with SASL. **This variant has not been tested in this repo**; use it as a starting point.

1. On the broker, define a `SASL_PLAINTEXT` listener with the `PLAIN` mechanism and a user for the MCP. The `mcp-confluent` repo includes a SASL broker example in `docker-compose.cp-test.yml` you can use as a model.
2. In the `platform` connection of the YAML add the credentials and force the protocol (the client defaults to `sasl_ssl`):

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

For mTLS or an internal CA, use `extra_properties` and the `NODE_EXTRA_CA_CERTS` environment variable.

Next: [02. Cloud with Terraform](02-cloud-terraform.en.md). If you only want to try Platform, jump to [03](03-connect-mcp.en.md) and use `config.platform.yaml`.
