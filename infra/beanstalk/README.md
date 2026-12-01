# Paquete Docker para Elastic Beanstalk

`create-dockerrun.mjs` genera el archivo `Dockerrun.aws.json` versión 1 para
un servicio, con su puerto correcto y una imagen privada de ECR fijada por
digest SHA-256. El directorio de salida debe existir y no debe contener ya el
archivo; el generador no lo sobrescribe ni añade secretos.

Ejemplo en PowerShell, después de publicar una imagen y obtener su digest:

```powershell
New-Item -ItemType Directory -Path .\bundle-identity
node .\infra\beanstalk\create-dockerrun.mjs identity-service '<cuenta>.dkr.ecr.us-east-1.amazonaws.com/omnisync-qa/identity-service@sha256:<digest>' .\bundle-identity
```

La URI debe ser la devuelta por ECR, con el digest completo de 64 caracteres;
los marcadores del ejemplo no son valores válidos. Para Catalog usar
`catalog-service` tanto como argumento como al final del nombre del
repositorio. El formato del repositorio corresponde al módulo
`infra/terraform/modules/ecr_repositories`.

El archivo generado es solo un componente del despliegue. Antes de usarlo
hay que implementar y verificar el entorno privado de Elastic Beanstalk,
el perfil de instancia con acceso de lectura a ECR, la conectividad a ECR/S3,
la configuración y los secretos, y los health checks. Además hay que verificar
el soporte real de digest y los permisos en Learner Lab. No publicar ni
desplegar sin revisar costos y autorización; el workflow CD sigue deshabilitado.

Pruebas locales:

```powershell
node --test .\infra\beanstalk\create-dockerrun.test.mjs
```
