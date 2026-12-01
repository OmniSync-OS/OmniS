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

Las pruebas usan un proveedor AWS simulado y no crean recursos:

```powershell
terraform init -backend=false -input=false -lockfile=readonly
terraform validate
terraform test
```
