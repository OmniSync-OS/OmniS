# Stack QA: Keycloak, Identity, Catalog y API pública

Compone los módulos `keycloak_private`, `beanstalk_private` (listener HTTP) y
`private_api` sobre la red, RDS, nodo de acceso y secretos ya desplegados (lee
sus estados locales con `terraform_remote_state`). La entrada es la URL HTTPS de
API Gateway (`execute-api`); el tramo API Gateway → balanceadores internos viaja
**sin cifrar dentro de la VPC** hasta que exista el dominio con certificado
(entonces se cambia a `HTTPS` y se añade el certificado ACM).

Costo aproximado de lo que crea (3 ALB + 3 instancias `t3.small` + VPC link):
unos 3-4 USD por día mientras exista, además de NAT y RDS ya activos.
No contiene credenciales: las lee de Secrets Manager en tiempo de ejecución.
Los scripts nunca imprimen los valores de los secretos.

## Orden de despliegue

Ejecute desde la raíz del repositorio, con el laboratorio activo y credenciales
vigentes. Cada `apply` se revisa antes (`plan`) y requiere su confirmación.

1. **Secretos** (pide la cadena de MongoDB Atlas sin mostrarla y genera el resto):
   ```powershell
   .\infra\scripts\qa-ops.ps1 -Action InitSecrets
   ```
2. **Bundles de Beanstalk** (imágenes fijadas por digest; el bucket se crea
   privado si no existe; use un nombre único):
   ```powershell
   .\infra\scripts\qa-ops.ps1 -Action PublishBundle -Service identity-service -Tag qa-3157155 -Bucket <bucket>
   .\infra\scripts\qa-ops.ps1 -Action PublishBundle -Service catalog-service -Tag qa-edea79c -Bucket <bucket>
   ```
3. **Infraestructura**:
   ```powershell
   $s = 'infra\terraform\stacks\qa_services'
   terraform "-chdir=$s" init
   terraform "-chdir=$s" plan -input=false '-var=bundle_bucket=<bucket>' `
     '-var=identity_bundle_key=bundles/identity-service/qa-3157155.zip' `
     '-var=catalog_bundle_key=bundles/catalog-service/qa-edea79c.zip' `
     '-var=identity_version_label=identity-qa-3157155' '-var=catalog_version_label=catalog-qa-edea79c' `
     '-out=qa-services.tfplan'
   terraform "-chdir=$s" apply qa-services.tfplan
   ```
   Los entornos arrancan con direcciones provisionales en los secretos; es normal
   que Identity y Catalog rechacen tokens hasta el paso 5.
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
