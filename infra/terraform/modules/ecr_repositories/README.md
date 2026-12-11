# Repositorios ECR: módulo en preparación

Este módulo define dos repositorios privados, uno para Identity y otro para
Catalog, bajo un espacio de nombres por entorno. Los tags son inmutables,
las imágenes se cifran con AES-256 y se solicita un escaneo al publicar.
El escaneo no bloquea por sí solo imágenes vulnerables: hace falta revisar
sus resultados y definir una política antes del despliegue.

No se eliminan automáticamente imágenes ni repositorios con imágenes.
El almacenamiento puede generar costos; hay que planificar la limpieza y
conservar las versiones necesarias para un eventual rollback. Un tag ya
publicado no se puede sobrescribir: el proceso de publicación deberá detectar
si ya existe y comprobar su digest antes de reutilizarlo.

El módulo no publica imágenes ni configura IAM, Elastic Beanstalk o CI/CD.
La salida privada a ECR también requiere conectividad a ECR y S3 mediante
endpoints o NAT; sus permisos y costos deben verificarse en Learner Lab.
No aplicar sin autorización y estimación de costos.

## Preparar el plan de QA

Este módulo también puede ejecutarse por separado como configuración raíz
para preparar los dos repositorios. No despliega los servicios ni el resto de
la infraestructura. En PowerShell, desde la raíz del monorepositorio:

```powershell
Set-Location .\infra\terraform\modules\ecr_repositories
$env:AWS_REGION = "us-east-1"
terraform init -input=false -lockfile=readonly
terraform validate
terraform plan -input=false '-var=name_prefix=omnisync-qa' '-out=qa-ecr.tfplan'
```

Las comillas simples mantienen completos los argumentos de `-var` y `-out`
en PowerShell.
Si `init` falla por acceso al registro y ya existe una copia local del
proveedor en el módulo de red de este equipo, se puede inicializar sin
consultar el registro:

```powershell
$providerDir = (Resolve-Path ..\network\.terraform\providers).Path
terraform init -input=false -lockfile=readonly "-plugin-dir=$providerDir"
```

Si esa carpeta no existe, hay que resolver la conexión al registro de
Terraform; no descargue proveedores de fuentes no verificadas.

Confirme previamente la cuenta y región del Learner Lab. El plan debe mostrar
dos repositorios nuevos, sin cambios ni eliminaciones de otros recursos.
Si muestra otra cosa, o si ya existen esos nombres, no aplique el plan: hay
que investigar el estado y la propiedad de los recursos primero. Preparar un
plan no demuestra que la cuenta tenga todos los permisos para aplicarlo.
Los planes y el estado son archivos locales sensibles: no compartirlos ni
subirlos a Git. Este módulo utiliza estado local por defecto; consérvelo de
forma segura durante la práctica y úselo para gestionar esos mismos recursos.
No ejecute el despliegue simultáneamente desde otra copia del estado.

No ejecutar `terraform apply` sin revisar el plan, los cargos y contar con
autorización. La limpieza tampoco es automática: los repositorios con imágenes
no se pueden destruir mientras `force_delete` sea falso. Antes de borrar
imágenes, revisar qué versiones y datos se necesitan y solicitar autorización
explícita. El estado de este módulo no administra Atlas ni los demás recursos.

Las pruebas usan un proveedor AWS simulado y no crean recursos:

```powershell
terraform init -backend=false -input=false -lockfile=readonly
terraform validate
terraform test
```
