# Terraform mínimo para la demo / Minimal Terraform for the demo
# Región / Region: AWS eu-west-1 (Irlanda / Ireland)
# Se eligió AWS porque Lightning Tables solo está disponible en AWS.
# AWS was chosen because Lightning Tables is only available on AWS.

terraform {
  required_providers {
    confluent = {
      source  = "confluentinc/confluent"
      version = "2.96.0"
    }
  }
}

# Credenciales: TF_VAR_confluent_cloud_api_key / TF_VAR_confluent_cloud_api_secret (variables de entorno)
# Credentials: TF_VAR_confluent_cloud_api_key / TF_VAR_confluent_cloud_api_secret (environment variables)
provider "confluent" {
  cloud_api_key    = var.confluent_cloud_api_key
  cloud_api_secret = var.confluent_cloud_api_secret
}

# --- Entorno con Stream Governance (da Schema Registry) / Environment with Stream Governance (gives Schema Registry)
resource "confluent_environment" "demo" {
  display_name = "${var.prefix}-${var.environment_name}"

  stream_governance {
    package = "ESSENTIALS"
  }
}

# --- Cluster Kafka / Kafka cluster
resource "confluent_kafka_cluster" "demo" {
  display_name = "${var.prefix}-demo-cluster"
  availability = "SINGLE_ZONE"
  cloud        = "AWS"
  region       = var.region

  standard {}

  environment {
    id = confluent_environment.demo.id
  }
}

data "confluent_schema_registry_cluster" "demo" {
  environment {
    id = confluent_environment.demo.id
  }

  depends_on = [confluent_kafka_cluster.demo]
}

# --- Service account administrador (lo usa el MCP open-source) / Admin service account (used by the open-source MCP)
resource "confluent_service_account" "admin" {
  display_name = "${var.prefix}-demo-mcp-admin"
  description  = "${var.prefix} - MCP demo - admin"
}

resource "confluent_role_binding" "admin_cluster" {
  principal   = "User:${confluent_service_account.admin.id}"
  role_name   = "CloudClusterAdmin"
  crn_pattern = confluent_kafka_cluster.demo.rbac_crn
}

resource "confluent_role_binding" "admin_environment" {
  principal   = "User:${confluent_service_account.admin.id}"
  role_name   = "EnvironmentAdmin"
  crn_pattern = confluent_environment.demo.resource_name
}

resource "confluent_api_key" "admin_kafka" {
  display_name = "${var.prefix}-demo-mcp-admin-kafka"
  owner {
    id          = confluent_service_account.admin.id
    api_version = confluent_service_account.admin.api_version
    kind        = confluent_service_account.admin.kind
  }
  managed_resource {
    id          = confluent_kafka_cluster.demo.id
    api_version = confluent_kafka_cluster.demo.api_version
    kind        = confluent_kafka_cluster.demo.kind
    environment {
      id = confluent_environment.demo.id
    }
  }
  depends_on = [confluent_role_binding.admin_cluster]
}

resource "confluent_api_key" "admin_sr" {
  display_name = "${var.prefix}-demo-mcp-admin-sr"
  owner {
    id          = confluent_service_account.admin.id
    api_version = confluent_service_account.admin.api_version
    kind        = confluent_service_account.admin.kind
  }
  managed_resource {
    id          = data.confluent_schema_registry_cluster.demo.id
    api_version = data.confluent_schema_registry_cluster.demo.api_version
    kind        = data.confluent_schema_registry_cluster.demo.kind
    environment {
      id = confluent_environment.demo.id
    }
  }
  depends_on = [confluent_role_binding.admin_environment]
}

# API key de Cloud (control plane: entornos, clusters, tags...) / Cloud API key (control plane)
resource "confluent_api_key" "admin_cloud" {
  display_name = "${var.prefix}-demo-mcp-admin-cloud"
  owner {
    id          = confluent_service_account.admin.id
    api_version = confluent_service_account.admin.api_version
    kind        = confluent_service_account.admin.kind
  }
  depends_on = [confluent_role_binding.admin_environment]
}

# --- Service account solo lectura (acto de seguridad) / Read-only service account (security act)
# Cluster Standard: permite RBAC sobre topics. / Standard cluster: RBAC on topics is supported.
resource "confluent_service_account" "readonly" {
  display_name = "${var.prefix}-demo-mcp-readonly"
  description  = "${var.prefix} - MCP demo - read only"
}

resource "confluent_role_binding" "readonly_topics" {
  principal   = "User:${confluent_service_account.readonly.id}"
  role_name   = "DeveloperRead"
  crn_pattern = "${confluent_kafka_cluster.demo.rbac_crn}/kafka=${confluent_kafka_cluster.demo.id}/topic=*"
}

# API key de Cloud del SA de solo lectura, para el MCP gestionado (cabecera Authorization: Basic)
# Cloud API key of the read-only SA, for the managed MCP (Authorization: Basic header)
resource "confluent_api_key" "readonly_cloud" {
  display_name = "${var.prefix}-demo-mcp-readonly-cloud"
  owner {
    id          = confluent_service_account.readonly.id
    api_version = confluent_service_account.readonly.api_version
    kind        = confluent_service_account.readonly.kind
  }
}

resource "confluent_role_binding" "readonly_subjects" {
  principal   = "User:${confluent_service_account.readonly.id}"
  role_name   = "DeveloperRead"
  crn_pattern = "${data.confluent_schema_registry_cluster.demo.resource_name}/subject=*"
}

resource "confluent_role_binding" "readonly_discovery" {
  principal   = "User:${confluent_service_account.readonly.id}"
  role_name   = "DataDiscovery"
  crn_pattern = confluent_environment.demo.resource_name
}
