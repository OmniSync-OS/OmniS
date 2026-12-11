# PostgreSQL privado para Identity: módulo en preparación

Este módulo define una instancia PostgreSQL RDS de una sola zona para QA.
Requiere dos subredes privadas en zonas distintas y no acepta conexiones hasta
que se indiquen grupos de seguridad autorizados. No crea una cuenta de
aplicación ni conecta el servicio Identity.

RDS genera y administra la contraseña maestra en Secrets Manager; Terraform
expone únicamente el ARN, no consulta ni guarda el valor de ese secreto. Antes
de conectar Identity hay que configurar una cuenta de aplicación con permisos
limitados y su propio secreto, un procedimiento seguro de inicialización y
rotación, y verificar los permisos disponibles del Learner Lab. RDS rota el
secreto maestro automáticamente; no copie su valor como contraseña fija ni
utilice la cuenta maestra como credencial del servicio.

Por defecto se habilitan cifrado, respaldo de un día, protección contra
borrado y una instantánea final. El identificador de la instantánea debe ser
único al borrar la instancia; desactivar la protección y eliminar datos requiere
una decisión explícita. RDS, Secrets Manager, respaldos e instantáneas pueden
generar cargos incluso cuando el laboratorio está cerrado.

El módulo no es un entorno desplegable: faltan la integración con la red y los
servicios, credenciales, permisos y comprobaciones de costo y conectividad. El
borrador `envs/dev` anterior sigue sin ser apto para aplicar. Las pruebas usan
un proveedor AWS simulado y no crean recursos:

```powershell
terraform init -backend=false -input=false -lockfile=readonly
terraform validate
terraform test
```
