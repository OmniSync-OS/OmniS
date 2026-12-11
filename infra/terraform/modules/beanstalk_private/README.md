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
Para la demostración privada, el grupo de seguridad de las instancias de
Catalog debe figurar en `allowed_listener_security_groups` de Identity,
además del grupo del nodo de acceso. Catalog debe usar el nombre TLS de
Identity y confiar en su certificado; autorizar el grupo no configura DNS ni
la confianza TLS. El ejemplo de prueba `tests/fixtures/private_demo` verifica
esta composición con AWS simulado y no debe aplicarse como entorno real.
No pasar valores secretos en variables Terraform o ajustes del entorno.
`secret_arn` es solamente el identificador de un secreto ya existente, no su
contenido; el perfil de instancia debe poder leer ese secreto y descifrarlo.
Use secretos distintos para cada servicio y para cada entorno.

El mínimo y máximo de instancias deben elegirse explícitamente. Dos entornos
implican dos ALB, instancias y otros cargos continuos; con el presupuesto de
Learner Lab hay que estimar costos y verificar permisos antes de cualquier
`apply`. Las pruebas son simuladas y no prueban comportamiento en AWS:

## Demostración privada sin dominio público

Una alternativa provisional es acceder a cada ALB interno mediante un túnel
de AWS Systems Manager Session Manager. La URL local solo funciona en el
equipo que abre el túnel; el DNS del ALB no es una dirección pública. Esta
ruta no pasa por API Gateway ni Cloudflare y no demuestra sus controles. Las
rutas internas de Identity quedan alcanzables por el túnel y siguen requiriendo
su clave de servicio; limite el acceso al nodo y al túnel a operadores de
confianza. No utilice esta alternativa como entrada pública de producción.

Todavía no se ha creado ni probado la infraestructura necesaria. Para usarla:

1. Verifique que Learner Lab permita Session Manager y port forwarding, y
   disponga de un nodo administrado en la VPC con SSM Agent 3.1.1374.0 o
   superior, perfil IAM y conectividad saliente a Systems Manager. Instale
   AWS CLI y el plugin de Session Manager en el equipo del operador. La
   sesión requiere permisos IAM para el nodo y el documento de sesión.
2. Autorice explícitamente el grupo de seguridad del nodo en
   `allowed_listener_security_groups` de cada servicio. El nodo también debe
   poder resolver el DNS privado y conectarse al puerto 443 del ALB.
   Restrinja las sesiones IAM: el port forwarding a un host remoto puede llegar
   a otros destinos que sean accesibles desde ese nodo. Session Manager no
   registra el contenido de las sesiones de port forwarding.
3. Configure para cada listener un certificado ACM cuyo nombre privado
   coincida con el nombre usado por el cliente. Para la demostración puede
   importarse un certificado emitido por una CA de pruebas confiada en el equipo
   del operador. El nombre no necesita DNS público para el ejemplo siguiente.
   Mantenga la clave privada fuera de Git y del estado de Terraform. Un
   certificado de pruebas no sustituye al certificado público posterior.
4. Configure y compruebe por separado Keycloak, la validación JWT, secretos,
   bases de datos y conectividad de los servicios. Catalog también debe confiar
   en el certificado usado para conectar con Identity. Una prueba de salud no
   verifica esas integraciones ni las rutas autenticadas.

Con los recursos desplegados y la sesión AWS configurada, abra un túnel
para Identity en PowerShell (sustituya los marcadores por valores reales):

```powershell
$instanceId = '<id-del-nodo-ssm>'
$albDns = '<dns-interno-del-alb-identity>'
aws ssm start-session --region us-east-1 --target $instanceId `
  --document-name AWS-StartPortForwardingSessionToRemoteHost `
  --parameters "host=$albDns,portNumber=443,localPortNumber=18443"
```

Mantenga la sesión abierta. En otra terminal, pruebe HTTPS conservando el
nombre del certificado y verificando la CA, sin desactivar la validación:

```powershell
curl.exe --connect-to identity.interno.example:443:127.0.0.1:18443 `
  --cacert C:\ruta\ca-demostracion.pem https://identity.interno.example/actuator/health
```

Sustituya `identity.interno.example` por el nombre incluido en el certificado.
Para Catalog, abra otra sesión al DNS de su ALB, use otro puerto local y el
nombre de su certificado. El nodo necesita salida hacia AWS y los servicios
necesitan conectividad a sus dependencias; redes privadas sin ruta de salida
no proporcionan esto automáticamente. Los endpoints privados y NAT pueden
tener costos. Consulte la [documentación de Session Manager](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-sessions-start.html)
para los requisitos y limitaciones.

Al finalizar, cierre ambas sesiones. El acceso definitivo con API Gateway,
dominio y Cloudflare requiere configuración y validación adicionales.

## Validación del módulo

```powershell
terraform init -backend=false -input=false -lockfile=readonly
terraform validate
terraform test
```
