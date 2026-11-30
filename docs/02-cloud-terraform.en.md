# 02. Confluent Cloud with Terraform

> **Status:** `apply` run against Confluent Cloud AWS `eu-west-1`: 26 resources in total (13 from the base + 13 from the act 07 flow). Run it once before presenting.
>
> **Cost:** it creates a **Standard** cluster, Stream Governance Essentials and a Datagen connector. They cost money while they exist. The connector, per the console, is about $0.038/hour plus about $0.0275/GB. Destroy everything with document [99](99-cleanup.en.md).

## What it creates

| Resource | Purpose |
|---|---|
| Environment `mcp-demo` with Stream Governance **Essentials** | Provides Schema Registry |
| **Standard** Kafka cluster in AWS `eu-west-1` (Ireland) | The Cloud broker. AWS was chosen because Lightning Tables (document 06) only exists on AWS |
| Service account `demo-mcp-admin` + `CloudClusterAdmin` + `EnvironmentAdmin` | Used by the open-source MCP |
| Admin API keys: Kafka, Schema Registry and Cloud | MCP credentials |
| Service account `demo-mcp-readonly` + `DeveloperRead` (topics and subjects) + `DataDiscovery` | Security act |
| Cloud API key for `readonly` | Connect the managed MCP with limited permissions |
| Topic `demo.datagen-orders` (3 partitions) | Flow of [act 07](07-troubleshooting.en.md) |
| Service account `JSOTO-demo-connector` + 3 ACLs (WRITE and DESCRIBE on the topic, DESCRIBE on the cluster) + `ResourceOwner` on the subject `demo.datagen-orders-value` | Connector identity, with minimal permissions |
| Connector `JSOTO-datagen-orders` (DatagenSource, Avro) | Generates orders into the topic |
| Service account `JSOTO-demo-consumer` + read ACLs (topic and group) + `DeveloperRead` on the subject + Kafka and Schema Registry API keys | Identity of the Docker consumer (`scripts/consumer.sh`) |

That is 13 resources more than the base, 26 in total.

**Variable `connector_access`** (bool, default `true`): with `-var connector_access=false` Terraform destroys the connector's 2 topic ACLs (WRITE and DESCRIBE) and the connector goes `FAILED`. It is scenario A of act 07; with the default value they are restored.

## Step 1. Create Terraform's Cloud API key (by hand)

Terraform needs a credential to start. Create it in the Confluent Cloud console (API keys, scope "Cloud resource management") or with the CLI:

```bash
confluent login
confluent api-key create --resource cloud
```

The owning account or service account needs a role such as `OrganizationAdmin`. Save the key and secret.

## Step 2. Export it in your terminal

```bash
export TF_VAR_confluent_cloud_api_key="<key>"
export TF_VAR_confluent_cloud_api_secret="<secret>"
```

It only lives in that terminal session. Do not write it into any file in the repo.

## Step 3. Apply

```bash
cd cloud/terraform
terraform init
terraform plan
terraform apply
```

Everything is created with the prefix `JSOTO-` (variable `prefix`) so you can find it in Confluent Cloud. Change it with `-var prefix=OTHER` or in a `terraform.tfvars`.

Review the `plan` before confirming. Role bindings take time to propagate: the provider waits about 90 s by default, and a transient 403 may appear. The 13 resources of act 07 add on the order of 1-2 min plus the connector provisioning (the exact figure was not measured).

Without variables, `apply` leaves the connector with all its permissions (`connector_access=true`).

## Step 4. Fill in `mcp/secrets.env`

**Quick way** (tested in zsh): this block reads Terraform's outputs, strips the `SASL_SSL://` prefix and writes the file with permissions `600`. The secrets never appear on screen.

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

Check the result without showing secrets: `sed -E 's/(SECRET)=.*/\1=***/' mcp/secrets.env`.

**Or by hand**, to see what each variable is:

```bash
cp ../../mcp/secrets.env.example ../../mcp/secrets.env
```

Edit `mcp/secrets.env` and fill each variable from Terraform's output. For the non-secret values:

```bash
terraform output environment_id
terraform output kafka_cluster_id
terraform output kafka_bootstrap
terraform output kafka_rest_endpoint
terraform output schema_registry_endpoint
```

For secrets use `-raw` (do not paste them into chats or screenshots):

```bash
terraform output -raw admin_kafka_api_secret
terraform output -raw admin_sr_api_secret
terraform output -raw admin_cloud_api_secret
```

| `secrets.env` variable | Terraform output |
|---|---|
| `CLOUD_ENV_ID` | `environment_id` |
| `CLOUD_KAFKA_CLUSTER_ID` | `kafka_cluster_id` |
| `CLOUD_BOOTSTRAP` | `kafka_bootstrap` **without the `SASL_SSL://` prefix** |
| `CLOUD_KAFKA_REST_ENDPOINT` | `kafka_rest_endpoint` |
| `CLOUD_SR_ENDPOINT` | `schema_registry_endpoint` |
| `CLOUD_KAFKA_API_KEY` / `_SECRET` | `admin_kafka_api_key` / `admin_kafka_api_secret` |
| `CLOUD_SR_API_KEY` / `_SECRET` | `admin_sr_api_key` / `admin_sr_api_secret` |
| `CLOUD_API_KEY` / `_SECRET` | `admin_cloud_api_key` / `admin_cloud_api_secret` |

Confluent Cloud's bootstrap usually comes with a protocol prefix; the MCP expects only `host:port`. If the connection fails, check this first.

## Note on RBAC

Role bindings on topics exist only on **Standard or higher** clusters, not Basic. That is why the cluster is Standard: the security act can then show permissions on topics, not only on schemas.

Next: [03. Connect the MCP to Claude Code](03-connect-mcp.en.md)
