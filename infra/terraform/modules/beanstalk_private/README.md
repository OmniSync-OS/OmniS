# Elastic Beanstalk privado: módulo en preparación

Este módulo describe **un** entorno Docker para Identity o Catalog: instancias
sin IP pública en subredes privadas y ALB interno con listener HTTPS en 443.
El puerto 80 del balanceador queda deshabilitado. Solo los grupos de seguridad
indicados pueden acceder al listener; las instancias aceptan tráfico HTTPS
del ALB en el puerto 443 del proxy de Elastic Beanstalk.
El bundle generado en `infra/beanstalk` configura nginx y genera un
certificado autofirmado en cada instancia. El ALB no valida el certificado
del destino; nginx reenvía por HTTP únicamente al proxy local por loopback.
Esta configuración debe probarse en AWS antes de considerarla lista.
La salida de las
instancias permite todo tráfico IPv4 en el grupo de seguridad; las rutas,
endpoints y políticas de red deben restringirse y verificarse por separado.

Se necesita una versión de aplicación ya empaquetada y subida a S3, una
plataforma Docker disponible, roles/perfil de instancia compatibles y un
certificado ACM. El módulo no crea estos elementos ni publica imágenes. El
archivo generado por `infra/beanstalk` es solo parte del bundle: deben
verificarse su formato, permisos y recuperación de la imagen en AWS.
El módulo requiere una plataforma Docker de Amazon Linux 2023.
Cada actualización necesita un `version_label` nuevo y un objeto S3 inmutable.
Terraform reemplaza la versión de aplicación anterior; conservar los bundles
en S3 y definir un procedimiento de rollback antes de desplegar.

El listener requiere un nombre DNS interno cubierto por el certificado.
Conectar API Gateway usando el ARN y el grupo de seguridad exportados, y
permitir su grupo de seguridad en `allowed_listener_security_groups`.
Catalog necesita además una ruta segura hacia Identity para `/internal/**`;
esta comunicación, Keycloak, Secrets Manager, PostgreSQL, MongoDB Atlas,
DNS y salida a Internet o endpoints privados aún no están integrados.
No pasar valores secretos en variables Terraform o ajustes del entorno.
`secret_arn` es solamente el identificador de un secreto ya existente, no su
contenido; el perfil de instancia debe poder leer ese secreto y descifrarlo.
Use secretos distintos para cada servicio y para cada entorno.

El mínimo y máximo de instancias deben elegirse explícitamente. Dos entornos
implican dos ALB, instancias y otros cargos continuos; con el presupuesto de
Learner Lab hay que estimar costos y verificar permisos antes de cualquier
`apply`. Las pruebas son simuladas y no prueban comportamiento en AWS:

```powershell
terraform init -backend=false -input=false -lockfile=readonly
terraform validate
terraform test
```
