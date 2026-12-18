# Identity Service

## PostgreSQL y migraciones

Flyway crea y actualiza el esquema al iniciar el servicio. Hibernate valida el
esquema, pero ya no lo modifica. Para una instalación nueva, configure un
PostgreSQL vacío con credenciales que permitan crear tablas y aplique las
migraciones iniciando el servicio. Los cambios futuros al esquema deben
agregarse como nuevas migraciones en `src/main/resources/db/migration`; no
modifique migraciones ya aplicadas.

Una base existente creada anteriormente con `ddl-auto: update` no tiene
historial de Flyway y el inicio fallará. No active `baseline-on-migrate`
automáticamente ni borre sus datos: haga una copia de seguridad, compare el
esquema y los datos con la migración inicial y defina y pruebe una estrategia
de adopción para esa base antes de migrarla. Para desarrollo, otra opción es
utilizar una base nueva si no necesita conservar los datos anteriores.

## Prueba de integración de persistencia

La prueba `TenantPersistenceTest` se ejecuta en CI contra un PostgreSQL nuevo
y comprueba la migración, la validación de Hibernate y la persistencia. Para
ejecutarla localmente, use una base PostgreSQL **de prueba**, no una base con
datos reales, y establezca `IDENTITY_DB_INTEGRATION_TEST=true`. La conexión por
defecto es `localhost:5435/identity_db` con usuario y contraseña `identity`;
se puede cambiar con `SPRING_DATASOURCE_URL`, `SPRING_DATASOURCE_USERNAME` y
`SPRING_DATASOURCE_PASSWORD`. Ejecute:

```powershell
.\gradlew.bat :apps:identity-service:test --tests "*TenantPersistenceTest"
```

Sin la variable de habilitación, esta prueba se omite para que las pruebas
unitarias no requieran PostgreSQL. La prueba no verifica todavía Keycloak ni
los flujos autenticados entre servicios.

## Identidad de tenant en el token

Cada tenant se representa como un grupo raíz de Keycloak llamado
`tenant-<UUID>`. El cliente de inicio de sesión debe incluir en los access
tokens el claim `groups` mediante el mapper estándar **Group Membership**, con
`Full group path` activado. Catalog acepta exactamente un grupo raíz de tenant;
si falta, está mal formado o hay más de uno, rechaza la operación. Las
membresías y los roles deben ser administrados por usuarios autorizados,
nunca por el propio usuario desde su perfil.

Este contrato reemplaza el claim escalar `tenant_id` anterior: los tokens o
clientes configurados para ese formato necesitan actualizarse. La
configuración de Keycloak usada en `e2e/playwright` es solo para pruebas y no
está lista para producción.

Ambos servicios validan también la audiencia de los access tokens. En
desarrollo Identity espera `omnisync-identity` y Catalog `omnisync-catalog`.
El perfil `prod` requiere configurar `IDENTITY_JWT_AUDIENCE` y
`CATALOG_JWT_AUDIENCE` respectivamente, además del issuer de Keycloak. Los
clientes autorizados deben incluir las audiencias necesarias mediante mappers
de Keycloak; un token dirigido únicamente a otro servicio se rechaza.

## Secretos por entorno

El perfil `prod` requiere `IDENTITY_SECRET_ARN` para Identity y
`CATALOG_SECRET_ARN` para Catalog. Cada variable contiene el ARN del secreto
correspondiente en AWS Secrets Manager, no sus valores. Use secretos separados
por servicio y por entorno, y conceda a cada perfil de instancia solo el
acceso que necesita. El contenido debe proporcionar las propiedades requeridas
por `application-prod.yaml`; no lo guarde en Terraform ni en el repositorio.
Como mínimo, Identity necesita `DB_HOST`, `DB_USERNAME`, `DB_PASSWORD`,
`KEYCLOAK_ISSUER_URI`, `IDENTITY_JWT_AUDIENCE`, `KEYCLOAK_SERVER_URL`,
`KEYCLOAK_ADMIN_CLIENT_SECRET` e `INTERNAL_API_KEY`. Catalog necesita
`MONGODB_ATLAS_URI`, `KEYCLOAK_ISSUER_URI`, `CATALOG_JWT_AUDIENCE`,
`IDENTITY_SERVICE_BASE_URL` e `INTERNAL_API_KEY`. La clave interna debe
coincidir en ambos secretos.

En `prod`, Identity exige TLS con `sslmode=verify-full`: `DB_HOST` debe ser el
endpoint de RDS, no una IP ni un alias. La imagen incluye el paquete global de
CA de RDS descargado desde AWS y verificado por SHA-256 durante su construcción.
Antes de una rotación de CA, actualice el checksum y reconstruya y pruebe la
imagen. El perfil requiere ese archivo de certificados incluso si el JAR se
ejecuta fuera de Docker.

La prueba `e2e/secrets-manager/secret-loading.test.mjs` inicia ambos servicios
en perfil `prod` contra un servidor local que simula Secrets Manager y bases
de prueba PostgreSQL y MongoDB reales. PostgreSQL de prueba no usa TLS: se
verifica primero que Identity lo rechaza y luego se sobrescribe la URL solo
para probar la carga de secretos. No verifica permisos IAM ni AWS real.
