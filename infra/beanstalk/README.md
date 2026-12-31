# Paquete Docker para Elastic Beanstalk

`create-dockerrun.mjs` genera el archivo `Dockerrun.aws.json` versión 1 para
un servicio, con su puerto correcto y una imagen privada de ECR fijada por
digest SHA-256. El directorio de salida debe existir y no debe contener ya el
ningún archivo; el generador no sobrescribe contenido ni añade secretos.
Incluye además la configuración y los hooks necesarios para HTTPS entre el
balanceador y el proxy nginx de la instancia.

Ejemplo en PowerShell, después de publicar una imagen y obtener su digest:

```powershell
New-Item -ItemType Directory -Path .\bundle-identity
node .\infra\beanstalk\create-dockerrun.mjs identity-service '<cuenta>.dkr.ecr.us-east-1.amazonaws.com/omnisync-qa/identity-service@sha256:<digest>' .\bundle-identity
```

La URI debe ser la devuelta por ECR, con el digest completo de 64 caracteres;
los marcadores del ejemplo no son valores válidos. Para Catalog usar
`catalog-service` (o `config-service`, `inventory-service`, `order-service`) tanto como argumento como al final del nombre del
repositorio. El formato del repositorio corresponde al módulo
`infra/terraform/modules/ecr_repositories`.

Para crear un ZIP con el contenido completo en la raíz, incluido `.platform`,
use el JDK 21:

```powershell
& "$env:JAVA_HOME\bin\jar.exe" --create --no-manifest --file .\identity-bundle.zip -C .\bundle-identity .
```

Los hooks generan un certificado autofirmado y una clave privada en cada
instancia, sin incluirlos en el paquete. El ALB cifra el tráfico hacia nginx
por HTTPS, pero **no valida el certificado del destino**; el acceso está
limitado mediante grupos de seguridad. Nginx reenvía al proxy local en HTTP
por loopback. Esto debe verificarse en el entorno real de AWS antes de usarlo.
Requiere la plataforma Docker de Amazon Linux 2023.

El paquete generado es solo un componente del despliegue. Antes de usarlo
hay que implementar y verificar el entorno privado de Elastic Beanstalk,
el perfil de instancia con acceso de lectura a ECR, la conectividad a ECR/S3,
la configuración y los secretos, y los health checks. Además hay que verificar
el soporte real de digest y los permisos en Learner Lab. No publicar ni
desplegar sin revisar costos y autorización; el workflow CD sigue deshabilitado.

Las imágenes de ambos servicios actualizan los paquetes del sistema durante
la construcción. Para obtener actualizaciones nuevas, reconstruya sin reutilizar
esa capa de caché y escanee la imagen resultante antes de desplegarla. El
escaneo básico de ECR cubre paquetes del sistema operativo; no sustituye un
análisis de dependencias Java ni garantiza que no existan vulnerabilidades.

Pruebas locales:

```powershell
node --test .\infra\beanstalk\create-dockerrun.test.mjs
node --test .\infra\beanstalk\backend-tls.test.mjs
```

La segunda prueba necesita Docker y usa las imágenes `eclipse-temurin:21-jdk`
y `nginx:alpine`; crea y elimina sus propios contenedores y volumen.
