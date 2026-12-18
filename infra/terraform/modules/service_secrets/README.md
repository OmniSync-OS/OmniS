# Secretos de los servicios

Este módulo crea únicamente los metadatos de secretos separados para
Identity, Catalog y Keycloak. **No crea versiones ni recibe valores secretos**, por lo
que los servicios no pueden iniciarse hasta que un operador autorizado
configure el contenido de cada secreto en Secrets Manager. Las propiedades
requeridas están documentadas en `apps/identity-service/README.md`.
No pase contraseñas mediante Terraform, variables de comandos ni Git.

El secreto de Keycloak tampoco tiene valor inicial. Revise el plan antes de
aplicar: el secreto adicional genera cargos y su uso requiere configurar sus
valores fuera de Terraform.

Separar secretos no garantiza aislamiento IAM: si ambas instancias utilizan
LabInstanceProfile/LabRole, comparten los permisos de ese rol. Verifique los
permisos reales y trate esta limitación como propia del laboratorio, no como
aislamiento de producción. La rotación de credenciales de aplicación y la
reconciliación después de una rotación deben definirse antes de producción.

Los secretos y sus llamadas pueden generar cargos. Por defecto, al destruirlos
se programa su eliminación con siete días de recuperación; los nombres pueden
permanecer reservados mientras estén pendientes. Para poder recrearlos en una
práctica posterior se puede optar por `recovery_window_in_days = 0`, pero esto
elimina los valores permanentemente al destruir. Use esa opción solo después
de recibir autorización explícita y revisar qué datos deben conservarse.

Las pruebas usan AWS simulado y no crean recursos:

```powershell
terraform init -backend=false -input=false -lockfile=readonly
terraform validate
terraform test
```
