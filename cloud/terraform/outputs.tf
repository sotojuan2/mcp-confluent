# Valores para pegar en mcp/secrets.env y en la config del MCP
# Values to paste into mcp/secrets.env and the MCP config

output "environment_id" {
  value = confluent_environment.demo.id
}

output "kafka_cluster_id" {
  value = confluent_kafka_cluster.demo.id
}

output "kafka_bootstrap" {
  value = confluent_kafka_cluster.demo.bootstrap_endpoint
}

output "kafka_rest_endpoint" {
  value = confluent_kafka_cluster.demo.rest_endpoint
}

output "schema_registry_endpoint" {
  value = data.confluent_schema_registry_cluster.demo.rest_endpoint
}

output "admin_kafka_api_key" {
  value = confluent_api_key.admin_kafka.id
}

output "admin_kafka_api_secret" {
  value     = confluent_api_key.admin_kafka.secret
  sensitive = true
}

output "admin_sr_api_key" {
  value = confluent_api_key.admin_sr.id
}

output "admin_sr_api_secret" {
  value     = confluent_api_key.admin_sr.secret
  sensitive = true
}

output "admin_cloud_api_key" {
  value = confluent_api_key.admin_cloud.id
}

output "readonly_cloud_api_key" {
  value = confluent_api_key.readonly_cloud.id
}

output "readonly_cloud_api_secret" {
  value     = confluent_api_key.readonly_cloud.secret
  sensitive = true
}

output "admin_cloud_api_secret" {
  value     = confluent_api_key.admin_cloud.secret
  sensitive = true
}

# --- Flujo de troubleshooting (troubleshooting.tf) / Troubleshooting flow
output "demo_topic" {
  value = confluent_kafka_topic.datagen_orders.topic_name
}

output "demo_connector_id" {
  value = confluent_connector.datagen_orders.id
}

output "demo_connector_name" {
  value = confluent_connector.datagen_orders.config_nonsensitive["name"]
}

output "connector_sa_id" {
  value = confluent_service_account.connector.id
}

output "consumer_sa_id" {
  value = confluent_service_account.consumer.id
}

output "consumer_group_id" {
  value = "${var.prefix}-demo-consumer"
}

output "consumer_kafka_api_key" {
  value = confluent_api_key.consumer_kafka.id
}

output "consumer_kafka_api_secret" {
  value     = confluent_api_key.consumer_kafka.secret
  sensitive = true
}

output "consumer_sr_api_key" {
  value = confluent_api_key.consumer_sr.id
}

output "consumer_sr_api_secret" {
  value     = confluent_api_key.consumer_sr.secret
  sensitive = true
}

output "admin_sa_id" {
  value = confluent_service_account.admin.id
}
