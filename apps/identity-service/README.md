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
