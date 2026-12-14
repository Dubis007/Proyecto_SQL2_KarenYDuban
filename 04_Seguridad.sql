-- Se debe implementar un esquema de seguridad detallado con 20
 -- requerimientos específicos.
 
 USE e_commerce;
 
-- 1. Rol Administrador_Sistema con todos los privilegios
CREATE ROLE IF NOT EXISTS 'Administrador_Sistema';
GRANT ALL PRIVILEGES ON e_commerce.* TO 'Administrador_Sistema' WITH GRANT OPTION;

-- 2. Rol Gerente_Marketing con acceso de solo lectura a ventas y clientes
CREATE ROLE IF NOT EXISTS 'Gerente_Marketing';
GRANT SELECT ON e_commerce.ventas TO 'Gerente_Marketing';
GRANT SELECT ON e_commerce.clientes TO 'Gerente_Marketing';

-- 3. Rol Analista_Datos con solo lectura a todas las tablas, excepto auditoría
CREATE ROLE IF NOT EXISTS 'Analista_Datos';
GRANT SELECT ON e_commerce.categorias TO 'Analista_Datos';
GRANT SELECT ON e_commerce.proveedores TO 'Analista_Datos';
GRANT SELECT ON e_commerce.sucursales TO 'Analista_Datos';
GRANT SELECT ON e_commerce.promociones TO 'Analista_Datos';
GRANT SELECT ON e_commerce.productos TO 'Analista_Datos';
GRANT SELECT ON e_commerce.clientes TO 'Analista_Datos';
GRANT SELECT ON e_commerce.ventas TO 'Analista_Datos';
GRANT SELECT ON e_commerce.detalle_ventas TO 'Analista_Datos';
GRANT SELECT ON e_commerce.carrito TO 'Analista_Datos';
GRANT SELECT ON e_commerce.carrito_detalle TO 'Analista_Datos';
GRANT SELECT ON e_commerce.vistas_productos TO 'Analista_Datos';
GRANT SELECT ON e_commerce.resenas TO 'Analista_Datos';
GRANT SELECT ON e_commerce.pagos TO 'Analista_Datos';
GRANT SELECT ON e_commerce.devoluciones TO 'Analista_Datos';
GRANT SELECT ON e_commerce.movimientos_stock TO 'Analista_Datos';
GRANT SELECT ON e_commerce.direcciones_envio TO 'Analista_Datos';
GRANT SELECT ON e_commerce.resumen_ventas_diarias TO 'Analista_Datos';
GRANT SELECT ON e_commerce.lista_reabastecimiento TO 'Analista_Datos';
GRANT SELECT ON e_commerce.ranking_productos TO 'Analista_Datos';
GRANT SELECT ON e_commerce.kpis_mensuales TO 'Analista_Datos';
GRANT SELECT ON e_commerce.reporte_proveedores_mensual TO 'Analista_Datos';
GRANT SELECT ON e_commerce.cupones_cumpleanos TO 'Analista_Datos';


-- 4. Rol Empleado_Inventario: solo ver productos y modificar stock y ubicación

CREATE ROLE IF NOT EXISTS 'Empleado_Inventario';
GRANT SELECT ON e_commerce.productos TO 'Empleado_Inventario';
GRANT UPDATE (stock, ubicacion, precio) ON e_commerce.productos TO 'Empleado_Inventario';

-- 14. Revocar permiso de UPDATE sobre la columna precio al rol Empleado_Inventario
REVOKE UPDATE (precio) ON e_commerce.productos FROM 'Empleado_Inventario';

-- 5. Rol Atencion_Cliente: ver clientes y ventas, sin modificar precios
CREATE ROLE IF NOT EXISTS 'Atencion_Cliente';
GRANT SELECT ON e_commerce.ventas TO 'Atencion_Cliente';
GRANT SELECT ON e_commerce.detalle_ventas TO 'Atencion_Cliente';
GRANT SELECT ON e_commerce.clientes TO 'Atencion_Cliente';

-- 6. Rol Auditor_Financiero: solo lectura a ventas, productos y logs de precios
CREATE ROLE IF NOT EXISTS 'Auditor_Financiero';
GRANT SELECT ON e_commerce.ventas TO 'Auditor_Financiero';
GRANT SELECT ON e_commerce.detalle_ventas TO 'Auditor_Financiero';
GRANT SELECT ON e_commerce.productos TO 'Auditor_Financiero';
GRANT SELECT ON e_commerce.log_cambios_precio TO 'Auditor_Financiero';

-- 17. Rol Visitante: solo puede ver la tabla productos
CREATE ROLE IF NOT EXISTS 'Visitante';
GRANT SELECT ON e_commerce.productos TO 'Visitante';

-- 7. admin_user
CREATE USER IF NOT EXISTS 'admin_user'@'localhost' IDENTIFIED BY 'Admin$2026Segura!';
GRANT 'Administrador_Sistema' TO 'admin_user'@'localhost';
SET DEFAULT ROLE 'Administrador_Sistema' TO 'admin_user'@'localhost';

-- 8. marketing_user
CREATE USER IF NOT EXISTS 'marketing_user'@'localhost' IDENTIFIED BY 'Mkt$2026Segura!';
GRANT 'Gerente_Marketing' TO 'marketing_user'@'localhost';
SET DEFAULT ROLE 'Gerente_Marketing' TO 'marketing_user'@'localhost';

-- 9. inventory_user
CREATE USER IF NOT EXISTS 'inventory_user'@'localhost' IDENTIFIED BY 'Inv$2026Segura!';
GRANT 'Empleado_Inventario' TO 'inventory_user'@'localhost';
SET DEFAULT ROLE 'Empleado_Inventario' TO 'inventory_user'@'localhost';

-- 10. support_user
CREATE USER IF NOT EXISTS 'support_user'@'localhost' IDENTIFIED BY 'Sup$2026Segura!';
GRANT 'Atencion_Cliente' TO 'support_user'@'localhost';
SET DEFAULT ROLE 'Atencion_Cliente' TO 'support_user'@'localhost';

-- 18. Limitar consultas por hora para Analista_Datos (en MySQL el límite se aplica al usuario que usa el rol)
CREATE USER IF NOT EXISTS 'analyst_user'@'localhost'
  IDENTIFIED BY 'Ana$2026Segura!'
  WITH MAX_QUERIES_PER_HOUR 100;
GRANT 'Analista_Datos' TO 'analyst_user'@'localhost';
SET DEFAULT ROLE 'Analista_Datos' TO 'analyst_user'@'localhost';

-- 11. Impedir DELETE o TRUNCATE para Analista_Datos:
-- En MySQL los permisos son por mínimo privilegio: al tener solo SELECT, DELETE y DROP/TRUNCATE están denegados.
SHOW GRANTS FOR 'Analista_Datos';

-- 12. Permiso para ejecutar procedimientos almacenados de reportes al rol Gerente_Marketing
-- Se otorga EXECUTE sobre e_commerce.* para que funcione antes de ejecutar 07_Procedimientos_Almacenados.sql
GRANT EXECUTE ON e_commerce.* TO 'Gerente_Marketing';

-- 13. Vista v_info_clientes_basica (oculta contraseña, dirección exacta, fecha de nacimiento y gasto)
CREATE OR REPLACE VIEW v_info_clientes_basica AS
SELECT 
    id_cliente,
    nombre,
    apellido,
    email,
    ciudad,
    region,
    nivel_lealtad,
    activo
FROM clientes;

GRANT SELECT ON e_commerce.v_info_clientes_basica TO 'Atencion_Cliente';

-- 15. Política de contraseñas seguras (requiere componente validate_password activo en el servidor)
-- Si ya está instalado en tu MySQL, descomenta la siguiente línea para exigir longitud >= 8 y política MEDIUM/STRONG:
-- SET GLOBAL validate_password.length = 8;
-- SET GLOBAL validate_password.policy = 'MEDIUM';

-- 16. Asegurar que root no pueda conectarse de forma remota (solo desde localhost)
DROP USER IF EXISTS 'root'@'%';

-- 19. Vista filtrada por sucursal del usuario conectado
CREATE OR REPLACE VIEW v_ventas_mi_sucursal AS
SELECT v.*
FROM ventas v
INNER JOIN usuario_sucursal us ON v.id_sucursal = us.id_sucursal
WHERE us.usuario_bd = SUBSTRING_INDEX(CURRENT_USER(), '@', 1);

GRANT SELECT ON e_commerce.v_ventas_mi_sucursal TO 'Gerente_Marketing', 'Atencion_Cliente', 'Auditor_Financiero';

-- 20. Auditoría de intentos de inicio de sesión fallidos
-- Aumenta la verbosidad del log de errores del servidor (registra accesos denegados)
SET GLOBAL log_error_verbosity = 3;
-- Además contamos con la tabla e_commerce.log_intentos_login para registrar intentos fallidos desde la aplicación.

FLUSH PRIVILEGES;
 