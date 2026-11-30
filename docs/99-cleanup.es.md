# 99. Limpieza

## 1. Destruir Confluent Cloud (importante: deja de costar)

Primero para el consumer de Docker del acto 07 y elimina lo que Terraform **no** gestiona (la tabla del acto 06, las Global API keys y los conectores de la consola). Un conector sigue facturando mientras exista:

```bash
scripts/consumer.sh stop
docker rm jsoto-demo-consumer
ENV_ID=$(terraform -chdir=cloud/terraform output -raw environment_id)
LKC_ID=$(terraform -chdir=cloud/terraform output -raw kafka_cluster_id)
confluent rtce rtce-topic delete demo.orders --environment "$ENV_ID" --cluster "$LKC_ID"
confluent connect cluster list --environment "$ENV_ID" --cluster "$LKC_ID"
```

La lista de conectores muestra el ID (`lcc-...`) de cada uno. Borra los que **no** sean de Terraform, sustituyendo el ID (ejemplo):

```bash
confluent connect cluster delete lcc-abc123 --environment "$ENV_ID" --cluster "$LKC_ID"
```

**API keys:** las que creó Terraform (Kafka, Schema Registry y Cloud de las service accounts `demo-*`) las borra `terraform destroy`: no hagas nada. Solo tienes que borrar a mano las **Global API keys** que creaste en el acto 06 u 08. `confluent api-key list` lista las de **toda la organización**, incluidas las de otras personas, así que filtra por tus service accounts de la demo:

```bash
confluent iam service-account list -o json | python3 -c "
import sys,json,subprocess
sa={s['id']:s['name'] for s in json.load(sys.stdin) if s['name'].startswith('JSOTO-demo')}
for k in json.loads(subprocess.run(['confluent','api-key','list','-o','json'],capture_output=True,text=True).stdout):
    if k['owner'] in sa: print(k['key'],sa[k['owner']],k['resource_type'])
"
```

Las claves de tipo `kafka`, `schema-registry` y las `cloud` que coinciden con los outputs de Terraform son de Terraform. Si ves otra de tus service accounts, será una Global key creada por ti: bórrala sustituyendo el ID (ejemplo inventado, usa el que salga en la lista):

```bash
confluent api-key delete ABCDEFGHIJKLMNOP
```

> **Copia los bloques tal cual, sin `<...>` ni comentarios `#` al final de línea.** En zsh, `<ENV_ID>` se interpreta como una redirección de entrada y los `#` no son comentarios en un terminal interactivo: produce `zsh: parse error near '\n'`. Si `rtce-topic delete` responde que no existe, ignóralo.

Los conectores a borrar a mano son los lanzados desde la consola (por ejemplo *Sample Data*, el lanzador `sample_data`). **No** borres `JSOTO-datagen-orders`: lo gestiona Terraform, igual que sus service accounts, ACLs y el topic `demo.datagen-orders`, y `terraform destroy` los elimina. No se probó que `terraform destroy` funcione con el conector en ejecución: si falla, bórralo con `confluent connect cluster delete` y repite el destroy.

Con las variables `TF_VAR_confluent_cloud_api_key` y `TF_VAR_confluent_cloud_api_secret` aún exportadas:

```bash
cd cloud/terraform
terraform destroy
```

Revisa la lista antes de confirmar. Después comprueba en la consola de Confluent Cloud que el entorno `mcp-demo` y el cluster ya no existen.

Borra también a mano la **Cloud API key de Terraform** que creaste en el documento 02, si ya no la necesitas.

## 2. Parar Platform

```bash
cd platform
docker compose down -v
rm -rf vol
```

`-v` borra los volúmenes (datos). `vol/` contiene la configuración generada de Prometheus y Control Center; se regenera al volver a levantar.

## 3. Quitar los servidores MCP de Claude Code

```bash
claude mcp remove confluent
claude mcp remove confluent-mcp-global
claude mcp remove confluent-mcp-regional
claude mcp remove confluent-mcp-readonly
```

Algunos pueden no existir si no los registraste; ignora ese error.

## 4. Secretos locales

```bash
rm -f mcp/secrets.env
```

El state de Terraform (`cloud/terraform/terraform.tfstate*`) contiene secretos. Bórralo una vez destruida la infraestructura.
