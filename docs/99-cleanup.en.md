# 99. Cleanup

## 1. Destroy Confluent Cloud (important: stops the cost)

First stop the Docker consumer of act 07 and remove what Terraform does **not** manage (the act 06 table, the Global API keys and the connectors launched from the console). A connector keeps billing while it exists:

```bash
scripts/consumer.sh stop
docker rm jsoto-demo-consumer
ENV_ID=$(terraform -chdir=cloud/terraform output -raw environment_id)
LKC_ID=$(terraform -chdir=cloud/terraform output -raw kafka_cluster_id)
confluent rtce rtce-topic delete demo.orders --environment "$ENV_ID" --cluster "$LKC_ID"
confluent connect cluster list --environment "$ENV_ID" --cluster "$LKC_ID"
```

The connector list shows each one's ID (`lcc-...`). Delete the ones Terraform does **not** own, replacing the ID (example):

```bash
confluent connect cluster delete lcc-abc123 --environment "$ENV_ID" --cluster "$LKC_ID"
```

**API keys:** the ones Terraform created (Kafka, Schema Registry and Cloud keys of the `demo-*` service accounts) are deleted by `terraform destroy`: do nothing. You only need to delete by hand the **Global API keys** you created in act 06 or 08. `confluent api-key list` lists the keys of the **whole organization**, other people's included, so filter by your demo service accounts:

```bash
confluent iam service-account list -o json | python3 -c "
import sys,json,subprocess
sa={s['id']:s['name'] for s in json.load(sys.stdin) if s['name'].startswith('JSOTO-demo')}
for k in json.loads(subprocess.run(['confluent','api-key','list','-o','json'],capture_output=True,text=True).stdout):
    if k['owner'] in sa: print(k['key'],sa[k['owner']],k['resource_type'])
"
```

The `kafka` and `schema-registry` keys, and the `cloud` ones matching Terraform's outputs, belong to Terraform. If you see another one from your service accounts, it is a Global key you created: delete it, replacing the ID (made-up example, use the one in the list):

```bash
confluent api-key delete ABCDEFGHIJKLMNOP
```

> **Copy the blocks as they are, with no `<...>` and no trailing `#` comments.** In zsh, `<ENV_ID>` is read as an input redirection and `#` is not a comment in an interactive terminal: it gives `zsh: parse error near '\n'`. If `rtce-topic delete` says it does not exist, ignore it.

The connectors to delete by hand are those launched from the console (for example *Sample Data*, the `sample_data` launcher). Do **not** delete `JSOTO-datagen-orders`: Terraform manages it, along with its service accounts, ACLs and the `demo.datagen-orders` topic, and `terraform destroy` removes them. It was not tested that `terraform destroy` works with the connector running: if it fails, delete it with `confluent connect cluster delete` and run destroy again.

With `TF_VAR_confluent_cloud_api_key` and `TF_VAR_confluent_cloud_api_secret` still exported:

```bash
cd cloud/terraform
terraform destroy
```

Review the list before confirming. Then check in the Confluent Cloud console that the `mcp-demo` environment and the cluster no longer exist.

Also delete by hand the **Terraform Cloud API key** you created in document 02, if you no longer need it.

## 2. Stop Platform

```bash
cd platform
docker compose down -v
rm -rf vol
```

`-v` deletes the volumes (data). `vol/` holds the generated Prometheus and Control Center configuration; it is regenerated on the next start.

## 3. Remove the MCP servers from Claude Code

```bash
claude mcp remove confluent
claude mcp remove confluent-mcp-global
claude mcp remove confluent-mcp-regional
claude mcp remove confluent-mcp-readonly
```

Some may not exist if you did not register them; ignore that error.

## 4. Local secrets

```bash
rm -f mcp/secrets.env
```

Terraform state (`cloud/terraform/terraform.tfstate*`) contains secrets. Delete it once the infrastructure is destroyed.
