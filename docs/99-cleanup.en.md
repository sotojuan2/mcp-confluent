# 99. Cleanup

## 1. Destroy Confluent Cloud (important: stops the cost)

First remove what Terraform does **not** manage. It is created by hand in acts 06 and 07, and a connector keeps billing while it exists:

```bash
confluent rtce rtce-topic delete demo.orders --environment <ENV_ID> --cluster <LKC_ID>
confluent connect cluster list --environment <ENV_ID> --cluster <LKC_ID>     # then delete each connector:
confluent connect cluster delete <CONNECTOR_ID> --environment <ENV_ID> --cluster <LKC_ID>
confluent api-key list                                                        # find the Global keys of the demo service accounts
confluent api-key delete <GLOBAL_API_KEY>                                     # one for demo-mcp-admin (act 06), one for demo-mcp-readonly (act 07)
```

This includes any connector launched from the console (for example *Sample Data*) and the Datagen of act 06. Whether `terraform destroy` fails with connectors still present was not tested: delete them first.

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
