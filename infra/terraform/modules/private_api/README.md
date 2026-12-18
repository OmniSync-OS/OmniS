# Entrada privada de APIs: módulo en preparación

Este módulo define una API HTTP con dominio personalizado HTTPS, un VPC Link
en subredes privadas y conexiones TLS a listeners internos de Identity y
Catalog. Cada servicio tiene un autorizador JWT con su propia audiencia; solo
se publican las rutas de tenants y productos, no `/internal/**`. Por defecto
el dominio predeterminado `execute-api` queda deshabilitado.

Para una demostración temporal sin dominio propio se puede establecer
`use_execute_api_endpoint = true` y omitir `api_domain` y
`api_certificate_arn`. Esto habilita una URL pública HTTPS de AWS, mantiene
la autorización JWT y las integraciones privadas TLS, y no pasa por
Cloudflare. Es una entrada pública, no un túnel privado. Se debe revisar la
protección contra abuso y no tratarla como configuración final. Al obtener el
dominio, configurar el dominio y su certificado y desactivar esta opción:
el endpoint de AWS deja de aceptar solicitudes.

No es un entorno desplegable. Faltan los balanceadores y sus certificados,
el DNS, el issuer público y seguro de Keycloak, la configuración de los
servicios y la integración del entorno. Las reglas de entrada de los
balanceadores deben permitir TCP 443 exclusivamente desde el grupo de
seguridad del VPC Link. El certificado de cada listener debe ser válido para
su `tls_server_name` y confiable para API Gateway.
La URL de AWS resuelve únicamente la entrada pública: no elimina la necesidad
de un issuer HTTPS accesible para el autorizador ni de certificados confiables
en los listeners privados. Un certificado autofirmado no resuelve por sí solo
estos requisitos.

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
