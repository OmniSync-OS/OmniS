# Red de QA: módulo en preparación

Este módulo define dos subredes públicas y dos privadas en distintas zonas.
Las subredes privadas no asignan IP pública y, por defecto, no tienen una
ruta de salida a Internet. Un NAT Gateway único puede habilitarse con
`enable_nat_gateway = true`; genera cargos mientras exista y representa un
punto único de falla. No se debe habilitar sin revisar permisos y presupuesto.

El módulo no despliega los servicios ni es un entorno completo. El borrador
`envs/dev` todavía conecta servicios a subredes públicas y **no debe
aplicarse**. Falta integrar los servicios con la red privada, la entrada
mediante API Gateway y balanceadores, la salida necesaria para ECR, secretos y
MongoDB Atlas, y verificar la arquitectura y sus costos en el Learner Lab.

Las pruebas usan un proveedor AWS simulado y no crean recursos:

```powershell
terraform init -backend=false -input=false -lockfile=readonly
terraform validate
terraform test
```
