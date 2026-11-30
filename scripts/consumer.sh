#!/usr/bin/env bash
# Consumer Avro en Docker contra Confluent Cloud / Avro consumer in Docker against Confluent Cloud
# Uso / Usage: scripts/consumer.sh start | stop | logs [--once] | status
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/.." && pwd)"
TF_DIR="$ROOT/cloud/terraform"
NAME="jsoto-demo-consumer"
IMAGE="confluentinc/cp-schema-registry:8.4.1" # misma versión que platform/docker-compose.yml
TOPIC="demo.datagen-orders"

tf_out() { terraform -chdir="$TF_DIR" output -raw "$1"; }

state() {
  local s
  s="$(docker inspect -f '{{.State.Status}}' "$NAME" 2>/dev/null)" || s=""
  echo "${s:-absent}"
}

cmd_start() {
  local st
  st="$(state)"
  if [ "$st" = "running" ]; then
    echo "$NAME ya está en marcha / already running"
    return 0
  fi
  # Parado: se recrea con el mismo group id (el offset se conserva en Cloud)
  # Stopped: recreate with the same group id (offset is kept in Cloud)
  if [ "$st" != "absent" ]; then docker rm "$NAME" >/dev/null; fi

  local envf
  envf="$(mktemp)"
  chmod 600 "$envf"
  trap 'rm -f "$envf"' EXIT
  {
    echo "BOOTSTRAP=$(tf_out kafka_bootstrap | sed 's#^[A-Z_]*://##')"
    echo "KAFKA_KEY=$(tf_out consumer_kafka_api_key)"
    echo "KAFKA_SECRET=$(tf_out consumer_kafka_api_secret)"
    echo "SR_URL=$(tf_out schema_registry_endpoint)"
    echo "SR_KEY=$(tf_out consumer_sr_api_key)"
    echo "SR_SECRET=$(tf_out consumer_sr_api_secret)"
    echo "GROUP=$(tf_out consumer_group_id)"
    echo "TOPIC=$TOPIC"
  } >"$envf"

  # Las variables se expanden DENTRO del contenedor / variables expand INSIDE the container
  # shellcheck disable=SC2016
  docker run -d --name "$NAME" --env-file "$envf" --entrypoint sh "$IMAGE" -c '
cat > /tmp/client.properties <<PROPS
security.protocol=SASL_SSL
sasl.mechanism=PLAIN
sasl.jaas.config=org.apache.kafka.common.security.plain.PlainLoginModule required username="$KAFKA_KEY" password="$KAFKA_SECRET";
PROPS
exec kafka-avro-console-consumer \
  --bootstrap-server "$BOOTSTRAP" \
  --consumer.config /tmp/client.properties \
  --topic "$TOPIC" --group "$GROUP" --from-beginning \
  --property print.key=true \
  --property key.deserializer=org.apache.kafka.common.serialization.StringDeserializer \
  --property schema.registry.url="$SR_URL" \
  --property basic.auth.credentials.source=USER_INFO \
  --property basic.auth.user.info="$SR_KEY:$SR_SECRET"
' >/dev/null
  rm -f "$envf"
  trap - EXIT
  echo "$NAME arrancado / started (group $(tf_out consumer_group_id))"
}

cmd_stop() {
  if [ "$(state)" = "running" ]; then
    docker stop "$NAME" >/dev/null
    echo "$NAME parado / stopped"
  else
    echo "$NAME no está en marcha / not running"
  fi
}

cmd_logs() {
  if [ "$(state)" = "absent" ]; then
    echo "$NAME no existe / does not exist" >&2
    exit 1
  fi
  if [ "${1:-}" = "--once" ]; then
    docker logs --tail 20 "$NAME"
  else
    docker logs --tail 20 -f "$NAME"
  fi
}

cmd_status() {
  local st
  st="$(state)"
  echo "$NAME: $st"
  [ "$st" = "running" ]
}

case "${1:-}" in
  start) cmd_start ;;
  stop) cmd_stop ;;
  logs) shift; cmd_logs "$@" ;;
  status) cmd_status ;;
  *) echo "Uso / Usage: $0 start|stop|logs [--once]|status" >&2; exit 2 ;;
esac
