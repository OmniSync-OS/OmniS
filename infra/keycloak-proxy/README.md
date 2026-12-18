# Prototipo de proxy HTTPS para Keycloak

Este prototipo recibe eventos de API Gateway HTTP API (formato 2.0) y reenvía
las rutas públicas del realm `omnisync` a un Keycloak privado mediante HTTPS.
Requiere `KEYCLOAK_UPSTREAM_ORIGIN`, `KEYCLOAK_PUBLIC_ORIGIN` y
`KEYCLOAK_CA_PEM`: la CA privada debe confiarse por separado y el certificado
del servidor debe coincidir con el nombre del origen. No se desactiva la
validación TLS. Los encabezados reenviados se sustituyen con valores conocidos.
La administración de Keycloak y el realm `master` no se exponen públicamente.

Las solicitudes y respuestas están limitadas a 3 MiB; el proxy no admite
streaming y la latencia y los límites de Lambda/API Gateway afectan su uso.
Las rutas con caracteres codificados en el path se rechazan. El prototipo aún
no incluye Terraform, despliegue, permisos IAM, certificados, configuración
de Keycloak, integración con Identity ni pruebas en AWS. Tampoco resuelve el
TLS entre API Gateway e Identity/Catalog. No es una solución lista para
producción. La gestión y rotación de la CA y de su clave privada se deben
diseñar antes de desplegar.

Las pruebas requieren Node.js 22, OpenSSL y Docker. Levantan un Keycloak
desechable en `start-dev`, reutilizan el realm de prueba y verifican discovery
y emisión de tokens; no usan la cuenta AWS ni configuran un realm de QA.
Ejecute:

```powershell
node --test infra\keycloak-proxy\handler.test.mjs
```
