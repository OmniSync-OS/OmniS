# Acceso privado con Session Manager

Este módulo prepara una instancia EC2 en una subred privada, sin IP pública
ni reglas de entrada, para administrar recursos mediante Session Manager.
Exige IMDSv2 y cifra el volumen raíz. La imagen se obtiene del parámetro
público de Amazon Linux 2023; debe verificarse que el agente SSM esté activo
y sea compatible con port forwarding en el entorno real.

El nodo permite salida TCP 443 a cualquier destino accesible para llegar a
Systems Manager y a los listeners privados. Solo permite PostgreSQL TCP 5432
hacia los grupos de seguridad indicados. Los recursos de destino también deben
autorizar el grupo exportado por este módulo. La subred necesita NAT o endpoints
compatibles; el perfil de instancia y el operador necesitan permisos SSM.
Session Manager no registra el contenido de los túneles de port forwarding.
Limite las sesiones a operadores autorizados, pues pueden alcanzar otros
destinos accesibles desde el nodo. Si los servicios usan el mismo LabRole,
no existe aislamiento IAM entre ellos por el mero uso de secretos separados.

El módulo no instala PostgreSQL ni configura usuarios, Keycloak o certificados.
No se ha verificado en Learner Lab. EC2, EBS, NAT y transferencia pueden generar
cargos incluso después de cerrar la sesión. La eliminación de la instancia
borra su volumen raíz: no almacene datos que deban conservarse en él.

Las pruebas usan AWS simulado; no crean recursos:

```powershell
terraform init -backend=false -input=false -lockfile=readonly
terraform validate
terraform test
```
