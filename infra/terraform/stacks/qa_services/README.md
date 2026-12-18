# Stack QA: Keycloak, Identity, Catalog y API pública

Compone los módulos `keycloak_private`, `beanstalk_private` (listener HTTP),
`dynamodb_config` e `inventory` (con `mariadb_private`, de estado propio) y `private_api` sobre la red, RDS, nodo de acceso y secretos ya desplegados (lee
sus estados locales con `terraform_remote_state`). La entrada es la URL HTTPS de
API Gateway (`execute-api`); el tramo API Gateway → balanceadores internos viaja
**sin cifrar dentro de la VPC** hasta que exista el dominio con certificado
(entonces se cambia a `HTTPS` y se añade el certificado ACM).

Costo aproximado de lo que crea (5 ALB + 5 instancias `t3.small` + VPC link):
unos 5-6 USD por día mientras exista, además de NAT y RDS ya activos.
No contiene credenciales: las lee de Secrets Manager en tiempo de ejecución.
Los scripts nunca imprimen los valores de los secretos.

## Orden de despliegue

Ejecute desde la raíz del repositorio, con el laboratorio activo y credenciales
vigentes. Cada `apply` se revisa antes (`plan`) y requiere su confirmación.

Antes, aplique `modules/service_secrets`, `modules/ecr_repositories` y `modules/mariadb_private` (crean el
secreto y el repositorio de cada servicio, y la base MariaDB) y, con la base ya creada,
ejecute `qa-ops.ps1 -Action BootstrapInventoryDb` (crea el usuario `inventory_app` desde el
nodo de acceso y guarda sus credenciales en el secreto; ninguna contraseña sale de AWS) y publique las imágenes en ECR.

1. **Secretos** (pide la cadena de MongoDB Atlas sin mostrarla y genera el resto):
   ```powershell
   .\infra\scripts\qa-ops.ps1 -Action InitSecrets
   ```
2. **Bundles de Beanstalk** (imágenes fijadas por digest; el bucket se crea
   privado si no existe; use un nombre único):
   ```powershell
   .\infra\scripts\qa-ops.ps1 -Action PublishBundle -Service identity-service -Tag qa-3157155 -Bucket <bucket>
   .\infra\scripts\qa-ops.ps1 -Action PublishBundle -Service catalog-service -Tag qa-edea79c -Bucket <bucket>
   .\infra\scripts\qa-ops.ps1 -Action PublishBundle -Service config-service -Tag <tag> -Bucket <bucket>
   .\infra\scripts\qa-ops.ps1 -Action PublishBundle -Service inventory-service -Tag <tag> -Bucket <bucket>
   ```
3. **Infraestructura**:
   ```powershell
   $s = 'infra\terraform\stacks\qa_services'
   terraform "-chdir=$s" init
   terraform "-chdir=$s" plan -input=false '-var=bundle_bucket=<bucket>' `
     '-var=identity_bundle_key=bundles/identity-service/qa-3157155.zip' `
     '-var=catalog_bundle_key=bundles/catalog-service/qa-edea79c.zip' `
     '-var=identity_version_label=identity-qa-3157155' '-var=catalog_version_label=catalog-qa-edea79c' `
     '-var=config_bundle_key=bundles/config-service/<tag>.zip' '-var=config_version_label=config-<tag>' `
     '-var=inventory_bundle_key=bundles/inventory-service/<tag>.zip' '-var=inventory_version_label=inventory-<tag>' `
     '-out=qa-services.tfplan'
   terraform "-chdir=$s" apply qa-services.tfplan
   ```
   Los entornos arrancan con direcciones provisionales en los secretos; es normal
   que Identity y Catalog rechacen tokens hasta el paso 5.
   Si el stack **ya se desplegó** y el realm existe, añada al `plan` estas dos
   variables; sin ellas se borran las rutas protegidas del API:
   `'-var=enable_jwt_authorizers=true' '-var=keycloak_public_base_url=<api_url>'`
   (`<api_url>` sale de `terraform "-chdir=$s" output -raw api_url`).
4. **Atlas**: agregue la IP pública del NAT a la lista de acceso de red de Atlas
   (`aws ec2 describe-nat-gateways --region us-east-1 --query "NatGateways[].NatGatewayAddresses[].PublicIp"`).
5. **Direcciones reales y reinicio** (emisor público, Keycloak e Identity internos):
   ```powershell
   .\infra\scripts\qa-ops.ps1 -Action SetEndpoints
   ```
6. **Realm de Keycloak** (túnel SSM al nodo de acceso; `-WithE2EClient` crea un
   cliente de pruebas con *direct grant* que debe eliminarse al terminar):
   ```powershell
   .\infra\scripts\qa-ops.ps1 -Action BootstrapKeycloak -WithE2EClient
   ```
7. **Prueba extremo a extremo** contra la URL pública:
   ```powershell
   .\infra\scripts\qa-ops.ps1 -Action Smoke
   ```

## Límites conocidos

- No está probado en AWS: el comportamiento real de Learner Lab (permisos de
  `LabRole`, creación de ALB/VPC link) se verifica durante el `apply`.
- `restart-app-server` debe reiniciar el contenedor; si el emisor no cambia,
  reconstruya el entorno con `aws elasticbeanstalk rebuild-environment`.
- Keycloak es una instancia única con la imagen oficial en modo `start` y base
  en el RDS compartido: sin alta disponibilidad.
- El tráfico API Gateway → ALB es HTTP dentro de la VPC (decisión de QA).
- Las cabeceras `X-Forwarded-*` hacia Keycloak las fija API Gateway; si el
  emisor del discovery no coincide con la URL pública, el Smoke lo reporta.
