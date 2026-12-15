# Proyecto SQL II: Base de datos para comercio electrónico

Proyecto académico de diseño y desarrollo de una base de datos relacional para una plataforma de comercio electrónico. Incluye el esquema y datos de prueba, consultas analíticas y objetos programables de MySQL para apoyar la operación, automatización, auditoría y administración de permisos.

## Contenido

| Archivo | Descripción |
|---|---|
| [`01_Esquema_y_Datos.sql`](./01_Esquema_y_Datos.sql) | Crea la base de datos `E_commerce`, sus tablas y relaciones, y carga datos de ejemplo. |
| [`02_Consultas_Avanzadas.sql`](./02_Consultas_Avanzadas.sql) | Resuelve 20 preguntas de análisis de negocio: ventas, clientes, inventario, promociones, proveedores y demanda. |
| [`03_Funciones.sql`](./03_Funciones.sql) | Define 20 funciones reutilizables para cálculos y reglas de negocio, como totales, descuentos, validaciones y lealtad. |
| [`04_Seguridad.sql`](./04_Seguridad.sql) | Configura roles, usuarios, privilegios y vistas para distintos perfiles de acceso. |
| [`05_Triggers.sql`](./05_Triggers.sql) | Define 20 disparadores para validar operaciones, actualizar datos relacionados y generar registros de auditoría. |
| [`06_Eventos.sql`](./06_Eventos.sql) | Define 20 eventos programados para reportes, mantenimiento, alertas y tareas periódicas. |
| [`07_Procedimientos_Almacenados.sql`](./07_Procedimientos_Almacenados.sql) | Define 20 procedimientos para operaciones como ventas, pagos, devoluciones, inventario y reportes. |

## Modelo de datos

La base de datos se llama `E_commerce`. El modelo contempla, entre otras, las entidades de productos, categorías, proveedores, sucursales, clientes, ventas y detalles de venta. También incluye promociones, pagos, devoluciones, carritos, reseñas, movimientos de inventario, reportes y tablas de auditoría.

Los datos de ejemplo permiten ejecutar las consultas analíticas y probar las funciones, triggers y procedimientos sin tener que preparar registros manualmente.

## Requisitos

- MySQL **8.0.16 o posterior**.
- Un cliente capaz de ejecutar scripts completos de MySQL, por ejemplo MySQL Workbench.
- Una cuenta con permisos suficientes para crear bases de datos, funciones, triggers, procedimientos, eventos, roles y usuarios. Algunas instrucciones administrativas requieren privilegios elevados.

## Instalación y orden de ejecución

1. Abre una conexión al servidor MySQL desde tu cliente.
2. Ejecuta [`01_Esquema_y_Datos.sql`](./01_Esquema_y_Datos.sql) para crear y poblar la base de datos.
3. Ejecuta [`02_Consultas_Avanzadas.sql`](./02_Consultas_Avanzadas.sql) para revisar los análisis sobre los datos cargados. Este paso puede repetirse cuando quieras consultar los resultados.
4. Ejecuta [`03_Funciones.sql`](./03_Funciones.sql) para crear las funciones que utilizan algunos procedimientos.
5. Ejecuta [`05_Triggers.sql`](./05_Triggers.sql) para instalar las validaciones y automatizaciones asociadas a cambios en las tablas.
6. Ejecuta [`07_Procedimientos_Almacenados.sql`](./07_Procedimientos_Almacenados.sql) para crear y probar los procedimientos.
7. Ejecuta [`06_Eventos.sql`](./06_Eventos.sql) para instalar los eventos programados.
8. Ejecuta [`04_Seguridad.sql`](./04_Seguridad.sql) cuando los objetos de la base estén creados y quieras configurar los roles, usuarios y vistas de seguridad.

Ejecuta cada archivo como **script completo** para que el cliente procese correctamente las instrucciones `DELIMITER` usadas al definir funciones, triggers, eventos y procedimientos. Los archivos operan sobre `E_commerce`; mantén seleccionada la conexión correcta.

## Comprobaciones incluidas

Varios scripts incorporan consultas para verificar los objetos creados:

- Funciones: consultas de ejemplo al final de `03_Funciones.sql`.
- Triggers: `SHOW TRIGGERS FROM E_commerce`.
- Eventos: consulta del estado de `event_scheduler` y `SHOW EVENTS FROM E_commerce`.
- Procedimientos: `SHOW PROCEDURE STATUS` y llamadas de ejemplo al final de `07_Procedimientos_Almacenados.sql`.
- Seguridad: `SHOW GRANTS` para revisar los permisos de los roles.

Los eventos requieren que el planificador de MySQL esté habilitado y que la cuenta tenga permiso para cambiar esa configuración. El script de eventos intenta habilitarlo.

## Precauciones importantes

- **El script `01_Esquema_y_Datos.sql` elimina la base de datos `E_commerce` si ya existe y la vuelve a crear.** Su ejecución borra los datos previos de esa base; respalda cualquier información que necesites conservar.
- `04_Seguridad.sql` crea cuentas con credenciales de ejemplo y modifica usuarios, privilegios y parámetros globales del servidor. Revisa el archivo, reemplaza las credenciales antes de usarlo y confirma el impacto de sus instrucciones administrativas, incluida la eliminación de una cuenta `root` configurada para acceso remoto. No lo ejecutes sin autorización en un servidor compartido o de producción.
- `06_Eventos.sql` activa tareas automáticas. Algunas limpian tablas temporales o purgan registros que cumplen ciertas condiciones; revisa su código y el estado del planificador antes de habilitarlas en un entorno con datos reales.
- Los usuarios, contraseñas y datos incluidos son únicamente para demostración. No reutilices credenciales de ejemplo en despliegues reales.

## Alcance

El proyecto está preparado como ejercicio demostrativo sobre SQL y funcionalidades de MySQL. Antes de adaptarlo a producción, se deben revisar las políticas de acceso, credenciales, reglas de retención y eliminación de datos, configuración del planificador y necesidades de respaldo del entorno destino.
