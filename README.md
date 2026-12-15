# Proyecto de Base de Datos para un E-commerce

Proyecto académico desarrollado para el módulo **MySQL II** cuyo objetivo es diseñar e implementar el núcleo de una base de datos relacional (`E_commerce`) para una tienda en línea. Incluye el modelo normalizado con datos de prueba, 20 consultas analíticas de negocio, 20 funciones definidas por el usuario (UDFs), esquema de seguridad con roles y usuarios, 20 triggers de integridad y auditoría, 20 eventos programados y 20 procedimientos almacenados transaccionales.

## Integrantes

- **Duban Camilo Bernal Rodríguez**
- **Karen Yaritza Escobar Pinto**

## Estructura del proyecto

| Archivo                                                                    | Descripción                                                                                                                                           |
| -------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| [`01_Esquema_y_Datos.sql`](./01_Esquema_y_Datos.sql)                       | Crea la base de datos `E_commerce`, sus tablas y relaciones, y carga los datos iniciales de prueba.                                                   |
| [`02_Consultas_Avanzadas.sql`](./02_Consultas_Avanzadas.sql)               | Resuelve 20 preguntas de análisis y reporteo de negocio (ventas, clientes, inventario, cohortes, RFM, proveedores y demanda).                         |
| [`03_Funciones.sql`](./03_Funciones.sql)                                   | Implementa 20 funciones reutilizables para cálculos de negocio, validaciones, descuentos, envío, IVA y lealtad.                                       |
| [`04_Seguridad.sql`](./04_Seguridad.sql)                                   | Configura roles, usuarios, permisos por tabla/columna, vistas restringidas (`v_info_clientes_basica`, `v_ventas_mi_sucursal`) y auditoría de accesos. |
| [`05_Triggers.sql`](./05_Triggers.sql)                                     | Crea la tabla `log_cambios_precio` (si no existe) e implementa 20 triggers para validaciones, stock, auditoría y archivado.                           |
| [`06_Eventos.sql`](./06_Eventos.sql)                                       | Habilita `event_scheduler`, crea `reporte_ventas_semanales` y programa 20 eventos de mantenimiento, alertas y reportes periódicos.                    |
| [`07_Procedimientos_Almacenados.sql`](./07_Procedimientos_Almacenados.sql) | Implementa 20 procedimientos almacenados transaccionales para ventas, pagos, devoluciones, inventario, gestión de clientes y reportes.                |

## Modelo de datos

La base de datos `E_commerce` está estructurada sobre el motor **InnoDB** alrededor de seis entidades principales: **Categorías**, **Proveedores**, **Productos**, **Clientes**, **Ventas** y **Detalle de Ventas** (incluyendo `precio_unitario_congelado` para preservar el valor histórico). Además, integra tablas operativas y de soporte (`sucursales`, `promociones`, `carrito`, `carrito_detalle`, `pagos`, `devoluciones`, `resenas`, `direcciones_envio`, `movimientos_stock`), tablas de auditoría/alertas y tablas de reportes automáticos.

## Requisitos

- **MySQL Server 8.0.16 o superior**.
- Cliente SQL compatible con bloques `DELIMITER` (por ejemplo, **MySQL Workbench 8** o consola `mysql`).
- Usuario administrador (`root` o equivalente con `WITH GRANT OPTION` y privilegios `SUPER` / `SYSTEM_VARIABLES_ADMIN`) para crear la base de datos, roles, usuarios y activar el planificador de eventos.

## Instrucciones de ejecución

Ejecuta cada archivo **como script completo** en el siguiente orden exacto:

1. [`01_Esquema_y_Datos.sql`](./01_Esquema_y_Datos.sql) — Crea la base de datos `E_commerce`, todas sus tablas y carga los datos de ejemplo.
2. [`02_Consultas_Avanzadas.sql`](./02_Consultas_Avanzadas.sql) — Ejecuta las 20 consultas analíticas sobre los datos iniciales.
3. [`03_Funciones.sql`](./03_Funciones.sql) — Crea las 20 funciones definidas por el usuario y corre consultas de prueba.
4. [`04_Seguridad.sql`](./04_Seguridad.sql) — Crea los roles, usuarios, vistas de acceso restringido y asigna privilegios.
5. [`05_Triggers.sql`](./05_Triggers.sql) — Crea los 20 disparadores de validación, actualización y auditoría.
6. [`06_Eventos.sql`](./06_Eventos.sql) — Activa el `event_scheduler` y programa los 20 eventos automáticos.
7. [`07_Procedimientos_Almacenados.sql`](./07_Procedimientos_Almacenados.sql) — Crea los 20 procedimientos almacenados y ejecuta pruebas de lectura.

## Verificaciones incluidas

Al final de los scripts se incluyen comandos rápidos para validar la correcta creación de los objetos:

- **Funciones (`03`):** llamadas `SELECT` de ejemplo sobre cálculos y validaciones.
- **Seguridad (`04`):** `SHOW GRANTS FOR 'Analista_Datos';`.
- **Triggers (`05`):** `SHOW TRIGGERS FROM E_commerce;`.
- **Eventos (`06`):** `SHOW VARIABLES LIKE 'event_scheduler';` y `SHOW EVENTS FROM E_commerce;`.
- **Procedimientos (`07`):** `SHOW PROCEDURE STATUS WHERE Db = 'E_commerce';` y llamadas de lectura (`sp_ObtenerDashboardAdmin`, `sp_BuscarProductos`).

## Consideraciones técnicas

- **Reinicio de base de datos:** `01_Esquema_y_Datos.sql` ejecuta `DROP DATABASE IF EXISTS E_commerce;`, por lo que sobrescribe cualquier versión previa de esa base de datos.
- **Privilegios y credenciales de prueba:** `04_Seguridad.sql` crea usuarios con contraseñas demostrativas, elimina `'root'@'%'` para restringir el acceso remoto de `root` y modifica `log_error_verbosity`. No debe ejecutarse en un servidor de producción sin ajustar credenciales y políticas.
- **Codificación:** Los scripts `05`, `06` y `07` están escritos en ASCII estándar (sin caracteres especiales ni `ñ`) para evitar errores de codificación al abrir o ejecutar en MySQL Workbench 8.
