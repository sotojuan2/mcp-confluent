variable "region" {
  description = "Región AWS (debe soportar Lightning Tables) / AWS region (must support Lightning Tables)"
  type        = string
  default     = "eu-west-1"
}

variable "environment_name" {
  description = "Nombre del entorno / Environment name"
  type        = string
  default     = "mcp-demo"
}

variable "prefix" {
  description = "Prefijo de los nombres de todo lo creado, para localizarlo en Confluent Cloud / Prefix for every created resource name, to track it in Confluent Cloud"
  type        = string
  default     = "JSOTO"
}

variable "confluent_cloud_api_key" {
  description = "Cloud API key (env: TF_VAR_confluent_cloud_api_key)"
  type        = string
  sensitive   = true
}

variable "confluent_cloud_api_secret" {
  description = "Cloud API secret (env: TF_VAR_confluent_cloud_api_secret)"
  type        = string
  sensitive   = true
}

variable "connector_access" {
  description = "Concede al conector Datagen los ACLs de Kafka sobre el topic (false = revocar y provocar FAILED por autorización) / Grants the Datagen connector Kafka ACLs on the topic (false = revoke, connector goes FAILED on authorization)"
  type        = bool
  default     = true
}
