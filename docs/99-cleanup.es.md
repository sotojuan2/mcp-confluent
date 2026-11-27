# 99. Limpieza

## 1. Destruir Confluent Cloud (importante: deja de costar)

Primero elimina lo que Terraform **no** gestiona. Se crea a mano en los actos 06 y 07, y un conector sigue facturando mientras exista:

```bash
confluent rtce rtce-topic delete demo.orders --environment <ENV_ID> --cluster <LKC_ID>
confluent connect cluster list --environment <ENV_ID> --cluster <LKC_ID>     # y borra cada conector:
confluent connect cluster delete <CONNECTOR_ID> --environment <ENV_ID> --cluster <LKC_ID>
confluent api-key list                                                        # localiza las Global keys de las service accounts de la demo
confluent api-key delete <GLOBAL_API_KEY>                                     # una de demo-mcp-admin (acto 06), otra de demo-mcp-readonly (acto 07)
```

Incluye cualquier conector lanzado desde la consola (por ejemplo *Sample Data*) y el Datagen del acto 06. No se probó si `terraform destroy` falla con conectores presentes: bórralos antes.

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
