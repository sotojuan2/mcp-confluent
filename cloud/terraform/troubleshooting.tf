# Flujo Datagen -> topic -> consumer para escenarios de troubleshooting con un MCP
# Datagen -> topic -> consumer flow for MCP troubleshooting scenarios

locals {
  demo_topic     = "demo.datagen-orders"
  demo_subject   = "demo.datagen-orders-value"
  consumer_group = "${var.prefix}-demo-consumer"
  kafka_admin_creds = {
    key    = confluent_api_key.admin_kafka.id
    secret = confluent_api_key.admin_kafka.secret
  }
}

# --- Topic
resource "confluent_kafka_topic" "datagen_orders" {
  kafka_cluster {
    id = confluent_kafka_cluster.demo.id
  }
  topic_name       = local.demo_topic
  partitions_count = 3
  rest_endpoint    = confluent_kafka_cluster.demo.rest_endpoint
  credentials {
    key    = local.kafka_admin_creds.key
    secret = local.kafka_admin_creds.secret
  }
}

# =====================================================================
# Conector / Connector
# =====================================================================
resource "confluent_service_account" "connector" {
  display_name = "${var.prefix}-demo-connector"
  description  = "${var.prefix} - MCP demo - Datagen connector"
}

# ACLs del topic: revocables con -var connector_access=false
# Topic ACLs: revocable with -var connector_access=false
resource "confluent_kafka_acl" "connector_write" {
  count = var.connector_access ? 1 : 0
  kafka_cluster {
    id = confluent_kafka_cluster.demo.id
  }
  resource_type = "TOPIC"
  resource_name = local.demo_topic
  pattern_type  = "LITERAL"
  principal     = "User:${confluent_service_account.connector.id}"
  host          = "*"
  operation     = "WRITE"
  permission    = "ALLOW"
  rest_endpoint = confluent_kafka_cluster.demo.rest_endpoint
  credentials {
    key    = local.kafka_admin_creds.key
    secret = local.kafka_admin_creds.secret
  }
  depends_on = [confluent_kafka_topic.datagen_orders]
}

resource "confluent_kafka_acl" "connector_describe" {
  count = var.connector_access ? 1 : 0
  kafka_cluster {
    id = confluent_kafka_cluster.demo.id
  }
  resource_type = "TOPIC"
  resource_name = local.demo_topic
  pattern_type  = "LITERAL"
  principal     = "User:${confluent_service_account.connector.id}"
  host          = "*"
  operation     = "DESCRIBE"
  permission    = "ALLOW"
  rest_endpoint = confluent_kafka_cluster.demo.rest_endpoint
  credentials {
    key    = local.kafka_admin_creds.key
    secret = local.kafka_admin_creds.secret
  }
  depends_on = [confluent_kafka_topic.datagen_orders]
}

# DESCRIBE del cluster: permanente (no es el permiso que se revoca en la demo)
# Cluster DESCRIBE: permanent (not the permission revoked in the demo)
resource "confluent_kafka_acl" "connector_cluster_describe" {
  kafka_cluster {
    id = confluent_kafka_cluster.demo.id
  }
  resource_type = "CLUSTER"
  resource_name = "kafka-cluster"
  pattern_type  = "LITERAL"
  principal     = "User:${confluent_service_account.connector.id}"
  host          = "*"
  operation     = "DESCRIBE"
  permission    = "ALLOW"
  rest_endpoint = confluent_kafka_cluster.demo.rest_endpoint
  credentials {
    key    = local.kafka_admin_creds.key
    secret = local.kafka_admin_creds.secret
  }
}

# Schema Registry: siempre concedido (para que el fallo sea solo en el topic)
# Schema Registry: always granted (so the failure is only on the topic)
resource "confluent_role_binding" "connector_subject" {
  principal   = "User:${confluent_service_account.connector.id}"
  role_name   = "ResourceOwner"
  crn_pattern = "${data.confluent_schema_registry_cluster.demo.resource_name}/subject=${local.demo_subject}"
}

resource "confluent_connector" "datagen_orders" {
  environment {
    id = confluent_environment.demo.id
  }
  kafka_cluster {
    id = confluent_kafka_cluster.demo.id
  }

  config_sensitive = {}

  config_nonsensitive = {
    "connector.class"          = "DatagenSource"
    "name"                     = "${var.prefix}-datagen-orders"
    "kafka.auth.mode"          = "SERVICE_ACCOUNT"
    "kafka.service.account.id" = confluent_service_account.connector.id
    "kafka.topic"              = local.demo_topic
    "output.data.format"       = "AVRO"
    "schema.string" = jsonencode({
      type      = "record"
      name      = "Order"
      namespace = "demo"
      fields = [
        { name = "id", type = { type = "long", "arg.properties" = { range = { min = 1, max = 10 } } } },
        { name = "amount", type = { type = "double", "arg.properties" = { range = { min = 5, max = 500 } } } },
        { name = "created_at", type = { type = "string", "arg.properties" = { options = ["2026-11-26", "2026-11-27"] } } },
      ]
    })
    "schema.keyfield" = "id"
    "max.interval"    = "1000"
    "tasks.max"       = "1"
  }

  depends_on = [
    confluent_kafka_acl.connector_write,
    confluent_kafka_acl.connector_describe,
    confluent_kafka_acl.connector_cluster_describe,
    confluent_role_binding.connector_subject,
  ]
}

# =====================================================================
# Consumer
# =====================================================================
resource "confluent_service_account" "consumer" {
  display_name = "${var.prefix}-demo-consumer"
  description  = "${var.prefix} - MCP demo - consumer"
}

resource "confluent_kafka_acl" "consumer_topic_read" {
  kafka_cluster {
    id = confluent_kafka_cluster.demo.id
  }
  resource_type = "TOPIC"
  resource_name = local.demo_topic
  pattern_type  = "LITERAL"
  principal     = "User:${confluent_service_account.consumer.id}"
  host          = "*"
  operation     = "READ"
  permission    = "ALLOW"
  rest_endpoint = confluent_kafka_cluster.demo.rest_endpoint
  credentials {
    key    = local.kafka_admin_creds.key
    secret = local.kafka_admin_creds.secret
  }
  depends_on = [confluent_kafka_topic.datagen_orders]
}

resource "confluent_kafka_acl" "consumer_group_read" {
  kafka_cluster {
    id = confluent_kafka_cluster.demo.id
  }
  resource_type = "GROUP"
  resource_name = local.consumer_group
  pattern_type  = "PREFIXED"
  principal     = "User:${confluent_service_account.consumer.id}"
  host          = "*"
  operation     = "READ"
  permission    = "ALLOW"
  rest_endpoint = confluent_kafka_cluster.demo.rest_endpoint
  credentials {
    key    = local.kafka_admin_creds.key
    secret = local.kafka_admin_creds.secret
  }
}

resource "confluent_role_binding" "consumer_subject" {
  principal   = "User:${confluent_service_account.consumer.id}"
  role_name   = "DeveloperRead"
  crn_pattern = "${data.confluent_schema_registry_cluster.demo.resource_name}/subject=${local.demo_subject}"
}

resource "confluent_api_key" "consumer_kafka" {
  display_name = "${var.prefix}-demo-consumer-kafka"
  owner {
    id          = confluent_service_account.consumer.id
    api_version = confluent_service_account.consumer.api_version
    kind        = confluent_service_account.consumer.kind
  }
  managed_resource {
    id          = confluent_kafka_cluster.demo.id
    api_version = confluent_kafka_cluster.demo.api_version
    kind        = confluent_kafka_cluster.demo.kind
    environment {
      id = confluent_environment.demo.id
    }
  }
  depends_on = [
    confluent_kafka_acl.consumer_topic_read,
    confluent_kafka_acl.consumer_group_read,
  ]
}

resource "confluent_api_key" "consumer_sr" {
  display_name = "${var.prefix}-demo-consumer-sr"
  owner {
    id          = confluent_service_account.consumer.id
    api_version = confluent_service_account.consumer.api_version
    kind        = confluent_service_account.consumer.kind
  }
  managed_resource {
    id          = data.confluent_schema_registry_cluster.demo.id
    api_version = data.confluent_schema_registry_cluster.demo.api_version
    kind        = data.confluent_schema_registry_cluster.demo.kind
    environment {
      id = confluent_environment.demo.id
    }
  }
  depends_on = [confluent_role_binding.consumer_subject]
}
