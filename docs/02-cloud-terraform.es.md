# 02. Confluent Cloud con Terraform

> **Estado:** `apply` ejecutado contra Confluent Cloud AWS `eu-west-1`: 26 recursos en total (13 de la base + 13 del flujo del acto 07). Ejecútalo una vez antes de presentar.
>
> **Coste:** crea un cluster **Standard**, Stream Governance Essentials y un conector Datagen. Cuestan dinero mientras existan. El conector, según la consola, unos 0,038 $/hora más unos 0,0275 $/GB. Destrúyelo todo con el documento [99](99-cleanup.es.md).

## Qué crea

| Recurso | Para qué |
|---|---|
| Entorno `mcp-demo` con Stream Governance **Essentials** | Da Schema Registry |
| Cluster Kafka **Standard** en AWS `eu-west-1` (Irlanda) | El broker de Cloud. Se eligió AWS porque Lightning Tables (documento 06) solo existe en AWS |
| Service account `demo-mcp-admin` + `CloudClusterAdmin` + `EnvironmentAdmin` | Lo usa el MCP open-source |
| API keys del admin: Kafka, Schema Registry y Cloud | Credenciales del MCP |
| Service account `demo-mcp-readonly` + `DeveloperRead` (topics y subjects) + `DataDiscovery` | Acto de seguridad |
| API key de Cloud del `readonly` | Conectar el MCP gestionado con permisos limitados |
| Topic `demo.datagen-orders` (3 particiones) | Flujo del [acto 07](07-troubleshooting.es.md) |
| Service account `JSOTO-demo-connector` + 3 ACLs (WRITE y DESCRIBE sobre el topic, DESCRIBE sobre el cluster) + `ResourceOwner` sobre el subject `demo.datagen-orders-value` | Identidad del conector, con permisos mínimos |
| Conector `JSOTO-datagen-orders` (DatagenSource, Avro) | Genera pedidos en el topic |
| Service account `JSOTO-demo-consumer` + ACLs de lectura (topic y grupo) + `DeveloperRead` sobre el subject + API keys de Kafka y de Schema Registry | Identidad del consumer en Docker (`scripts/consumer.sh`) |

Son 13 recursos más que la base, 26 en total.

**Variable `connector_access`** (bool, por defecto `true`): con `-var connector_access=false` Terraform destruye las 2 ACLs del topic del conector (WRITE y DESCRIBE) y el conector pasa a `FAILED`. Es el escenario A del acto 07; con el valor por defecto se restauran.

## Paso 1. Crear la Cloud API key de Terraform (a mano)

Terraform necesita una credencial para empezar. Créala en la consola de Confluent Cloud (API keys, alcance "Cloud resource management") o con la CLI:

```bash
confluent login
confluent api-key create --resource cloud
```

La cuenta o service account dueño necesita un rol como `OrganizationAdmin`. Guarda la clave y el secreto.

## Paso 2. Exportarla en tu terminal

```bash
export TF_VAR_confluent_cloud_api_key="<key>"
export TF_VAR_confluent_cloud_api_secret="<secret>"
```

Solo vive en esa sesión de terminal. No la escribas en ningún fichero del repo.

## Paso 3. Aplicar

```bash
cd cloud/terraform
terraform init
terraform plan
terraform apply
```

Todo se crea con el prefijo `JSOTO-` (variable `prefix`) para localizarlo en Confluent Cloud. Cámbialo con `-var prefix=OTRO` o en un `terraform.tfvars`.

Revisa el `plan` antes de confirmar. Los role bindings tardan en propagarse: el provider espera unos 90 s por defecto, y puede aparecer algún 403 transitorio. Los 13 recursos del acto 07 añaden del orden de 1-2 min más el provisioning del conector (no se midió la cifra exacta).

Sin variables, el `apply` deja el conector con todos sus permisos (`connector_access=true`).

## Paso 4. Rellenar `mcp/secrets.env`

**Forma rápida** (probada en zsh): este bloque lee los outputs de Terraform, quita el prefijo `SASL_SSL://` y escribe el fichero con permisos `600`. Los secretos no salen por pantalla.

```bash
cd ../..    # repo root
o() { terraform -chdir=cloud/terraform output -raw "$1"; }
umask 077
{
echo "CLOUD_ENV_ID=$(o environment_id)"
echo "CLOUD_KAFKA_CLUSTER_ID=$(o kafka_cluster_id)"
echo "CLOUD_BOOTSTRAP=$(o kafka_bootstrap | sed 's#^SASL_SSL://##')"
echo "CLOUD_KAFKA_REST_ENDPOINT=$(o kafka_rest_endpoint)"
echo "CLOUD_SR_ENDPOINT=$(o schema_registry_endpoint)"
echo "CLOUD_KAFKA_API_KEY=$(o admin_kafka_api_key)"
echo "CLOUD_KAFKA_API_SECRET=$(o admin_kafka_api_secret)"
echo "CLOUD_SR_API_KEY=$(o admin_sr_api_key)"
echo "CLOUD_SR_API_SECRET=$(o admin_sr_api_secret)"
echo "CLOUD_API_KEY=$(o admin_cloud_api_key)"
echo "CLOUD_API_SECRET=$(o admin_cloud_api_secret)"
} > mcp/secrets.env
```

Comprueba el resultado sin mostrar secretos: `sed -E 's/(SECRET)=.*/\1=***/' mcp/secrets.env`.

**O a mano**, para ver qué es cada variable:

```bash
cp ../../mcp/secrets.env.example ../../mcp/secrets.env
```

Edita `mcp/secrets.env` y completa cada variable con la salida de Terraform. Para los valores que no son secretos:

```bash
terraform output environment_id
terraform output kafka_cluster_id
terraform output kafka_bootstrap
terraform output kafka_rest_endpoint
terraform output schema_registry_endpoint
```

Para los secretos usa `-raw` (no los pegues en chats ni capturas):

```bash
terraform output -raw admin_kafka_api_secret
terraform output -raw admin_sr_api_secret
terraform output -raw admin_cloud_api_secret
```

| Variable de `secrets.env` | Salida de Terraform |
|---|---|
| `CLOUD_ENV_ID` | `environment_id` |
| `CLOUD_KAFKA_CLUSTER_ID` | `kafka_cluster_id` |
| `CLOUD_BOOTSTRAP` | `kafka_bootstrap` **sin el prefijo `SASL_SSL://`** |
| `CLOUD_KAFKA_REST_ENDPOINT` | `kafka_rest_endpoint` |
| `CLOUD_SR_ENDPOINT` | `schema_registry_endpoint` |
| `CLOUD_KAFKA_API_KEY` / `_SECRET` | `admin_kafka_api_key` / `admin_kafka_api_secret` |
| `CLOUD_SR_API_KEY` / `_SECRET` | `admin_sr_api_key` / `admin_sr_api_secret` |
| `CLOUD_API_KEY` / `_SECRET` | `admin_cloud_api_key` / `admin_cloud_api_secret` |

El bootstrap de Confluent Cloud suele venir con un prefijo de protocolo; el MCP espera solo `host:puerto`. Si la conexión falla, revisa primero esto.

## Nota sobre RBAC

Los role bindings sobre topics solo existen en clusters **Standard o superiores**, no en Basic. Por eso el cluster es Standard: así el acto de seguridad puede mostrar permisos sobre topics, no solo sobre schemas.

Siguiente: [03. Conectar el MCP a Claude Code](03-connect-mcp.es.md)
