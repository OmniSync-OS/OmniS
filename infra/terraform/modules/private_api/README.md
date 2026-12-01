# Entrada privada de APIs: módulo en preparación

Este módulo define una API HTTP con dominio personalizado HTTPS, un VPC Link
en subredes privadas y conexiones TLS a listeners internos de Identity y
Catalog. Cada servicio tiene un autorizador JWT con su propia audiencia; solo
se publican las rutas de tenants y productos, no `/internal/**`. El dominio
predeterminado `execute-api` queda deshabilitado.

No es un entorno desplegable. Faltan los balanceadores y sus certificados,
el DNS, el issuer público y seguro de Keycloak, la configuración de los
servicios y la integración del entorno. Las reglas de entrada de los
balanceadores deben permitir TCP 443 exclusivamente desde el grupo de
seguridad del VPC Link. El certificado de cada listener debe ser válido para
su `tls_server_name` y confiable para API Gateway.

Deshabilitar `execute-api` por sí solo **no garantiza** que el origen no pueda
eludir Cloudflare WAF. La protección del origen, CORS y la compatibilidad con
el Learner Lab deben diseñarse y verificarse antes de desplegar. VPC Link,
balanceadores y tráfico pueden generar costos; no aplicar sin autorización.

Las pruebas usan un proveedor AWS simulado y no crean recursos:

```powershell
terraform init -backend=false -input=false -lockfile=readonly
terraform validate
terraform test
```
