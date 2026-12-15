-- Codigo sql de eventos programados (DDL).
-- Se implementan 20 eventos para automatizar tareas de mantenimiento y negocio.

USE E_commerce;

SET GLOBAL event_scheduler = ON;

CREATE TABLE IF NOT EXISTS reporte_ventas_semanales (
    id_reporte INT AUTO_INCREMENT PRIMARY KEY,
    fecha_inicio DATE NOT NULL,
    fecha_fin DATE NOT NULL,
    total_pedidos INT NOT NULL DEFAULT 0,
    ingresos_totales DECIMAL(14,2) NOT NULL DEFAULT 0.00,
    ticket_promedio DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    fecha_generacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS mv_resumen_ventas_categoria (
    id_categoria INT PRIMARY KEY,
    categoria VARCHAR(100) NOT NULL,
    total_unidades_vendidas INT NOT NULL DEFAULT 0,
    ingresos_totales DECIMAL(14,2) NOT NULL DEFAULT 0.00,
    ultima_actualizacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

DELIMITER //

-- 1. Genera un reporte semanal de ventas en reporte_ventas_semanales.
DROP EVENT IF EXISTS evt_generate_weekly_sales_report //
CREATE EVENT evt_generate_weekly_sales_report
ON SCHEDULE EVERY 1 WEEK
STARTS CURRENT_TIMESTAMP
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    INSERT INTO reporte_ventas_semanales (
        fecha_inicio,
        fecha_fin,
        total_pedidos,
        ingresos_totales,
        ticket_promedio
    )
    SELECT
        DATE_SUB(CURDATE(), INTERVAL 7 DAY),
        CURDATE(),
        COUNT(id_venta),
        COALESCE(SUM(total), 0.00),
        COALESCE(ROUND(AVG(total), 2), 0.00)
    FROM ventas
    WHERE estado <> 'Cancelado'
      AND fecha_venta >= DATE_SUB(NOW(), INTERVAL 7 DAY);
END //

-- 2. Borra tablas temporales de trabajo diariamente.
DROP EVENT IF EXISTS evt_cleanup_temp_tables_daily //
CREATE EVENT evt_cleanup_temp_tables_daily
ON SCHEDULE EVERY 1 DAY
STARTS (CURRENT_DATE + INTERVAL 1 DAY + INTERVAL 1 HOUR)
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    DROP TABLE IF EXISTS tmp_reporte_ventas;
    DROP TABLE IF EXISTS tmp_clientes_inactivos;
    DROP TABLE IF EXISTS tmp_productos_export;
END //

-- 3. Archiva logs con mas de 6 meses en logs_historicos mensualmente.
DROP EVENT IF EXISTS evt_archive_old_logs_monthly //
CREATE EVENT evt_archive_old_logs_monthly
ON SCHEDULE EVERY 1 MONTH
STARTS (CURRENT_DATE + INTERVAL 1 MONTH)
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    INSERT INTO logs_historicos (tabla_origen, registro_json, fecha_original)
    SELECT
        'log_cambios_precio',
        JSON_OBJECT(
            'id_log', id_log,
            'id_producto', id_producto,
            'precio_anterior', precio_anterior,
            'precio_nuevo', precio_nuevo,
            'usuario', usuario
        ),
        fecha_cambio
    FROM log_cambios_precio
    WHERE fecha_cambio < DATE_SUB(NOW(), INTERVAL 6 MONTH);

    DELETE FROM log_cambios_precio
     WHERE id_log > 0
       AND fecha_cambio < DATE_SUB(NOW(), INTERVAL 6 MONTH);

    INSERT INTO logs_historicos (tabla_origen, registro_json, fecha_original)
    SELECT
        'log_clientes',
        JSON_OBJECT(
            'id_log', id_log,
            'id_cliente', id_cliente,
            'accion', accion,
            'detalle', detalle
        ),
        fecha_log
    FROM log_clientes
    WHERE fecha_log < DATE_SUB(NOW(), INTERVAL 6 MONTH);

    DELETE FROM log_clientes
     WHERE id_log > 0
       AND fecha_log < DATE_SUB(NOW(), INTERVAL 6 MONTH);
END //

-- 4. Desactiva cada hora las promociones cuya fecha_fin ya expiro.
DROP EVENT IF EXISTS evt_deactivate_expired_promotions_hourly //
CREATE EVENT evt_deactivate_expired_promotions_hourly
ON SCHEDULE EVERY 1 HOUR
STARTS CURRENT_TIMESTAMP
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    UPDATE promociones
       SET activo = FALSE
     WHERE id_promocion > 0
       AND activo = TRUE
       AND fecha_fin < NOW();
END //

-- 5. Recalcula cada noche el nivel de lealtad de los clientes segun sus compras.
DROP EVENT IF EXISTS evt_recalculate_customer_loyalty_tiers_nightly //
CREATE EVENT evt_recalculate_customer_loyalty_tiers_nightly
ON SCHEDULE EVERY 1 DAY
STARTS CURRENT_TIMESTAMP
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    UPDATE clientes c
    LEFT JOIN (
        SELECT id_cliente, COALESCE(SUM(total), 0.00) AS gasto_total
        FROM ventas
        WHERE estado <> 'Cancelado'
        GROUP BY id_cliente
    ) v ON c.id_cliente = v.id_cliente
    SET c.nivel_lealtad = CASE
        WHEN COALESCE(v.gasto_total, 0.00) >= 3000000.00 THEN 'Oro'
        WHEN COALESCE(v.gasto_total, 0.00) >= 1000000.00 THEN 'Plata'
        ELSE 'Bronce'
    END
    WHERE c.id_cliente > 0;
END //

-- 6. Genera diariamente la lista de productos por debajo del stock minimo.
DROP EVENT IF EXISTS evt_generate_reorder_list_daily //
CREATE EVENT evt_generate_reorder_list_daily
ON SCHEDULE EVERY 1 DAY
STARTS CURRENT_TIMESTAMP
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    TRUNCATE TABLE lista_reabastecimiento;

    INSERT INTO lista_reabastecimiento (id_producto, stock_actual, stock_minimo, cantidad_sugerida)
    SELECT
        id_producto,
        stock,
        stock_minimo,
        GREATEST((stock_minimo * 2) - stock, 1)
    FROM productos
    WHERE eliminado = FALSE
      AND activo = TRUE
      AND stock < stock_minimo;
END //

-- 7. Reconstruye semanalmente los indices de las tablas principales.
DROP EVENT IF EXISTS evt_rebuild_indexes_weekly //
CREATE EVENT evt_rebuild_indexes_weekly
ON SCHEDULE EVERY 1 WEEK
STARTS (CURRENT_DATE + INTERVAL 1 WEEK + INTERVAL 3 HOUR)
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    ALTER TABLE productos ENGINE=InnoDB;
    ALTER TABLE clientes ENGINE=InnoDB;
    ALTER TABLE ventas ENGINE=InnoDB;
    ALTER TABLE detalle_ventas ENGINE=InnoDB;
END //

-- 8. Desactiva trimestralmente cuentas de clientes sin actividad en mas de un ano.
DROP EVENT IF EXISTS evt_suspend_inactive_accounts_quarterly //
CREATE EVENT evt_suspend_inactive_accounts_quarterly
ON SCHEDULE EVERY 1 QUARTER
STARTS (CURRENT_DATE + INTERVAL 1 DAY + INTERVAL 4 HOUR)
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    UPDATE clientes
       SET activo = FALSE
     WHERE id_cliente > 0
       AND activo = TRUE
       AND (
           (fecha_ultimo_pedido IS NOT NULL AND fecha_ultimo_pedido < DATE_SUB(NOW(), INTERVAL 1 YEAR))
           OR (fecha_ultimo_pedido IS NULL AND fecha_registro < DATE_SUB(NOW(), INTERVAL 1 YEAR))
       );
END //

-- 9. Agrega los datos de ventas del dia en resumen_ventas_diarias.
DROP EVENT IF EXISTS evt_aggregate_daily_sales_data //
CREATE EVENT evt_aggregate_daily_sales_data
ON SCHEDULE EVERY 1 DAY
STARTS CURRENT_TIMESTAMP
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    DECLARE v_total DECIMAL(14,2) DEFAULT 0.00;
    DECLARE v_pedidos INT DEFAULT 0;
    DECLARE v_ticket DECIMAL(12,2) DEFAULT 0.00;

    SELECT
        COALESCE(SUM(total), 0.00),
        COUNT(id_venta),
        COALESCE(ROUND(AVG(total), 2), 0.00)
      INTO v_total, v_pedidos, v_ticket
      FROM ventas
     WHERE DATE(fecha_venta) = CURDATE()
       AND estado <> 'Cancelado';

    INSERT INTO resumen_ventas_diarias (fecha, total_ventas, cantidad_pedidos, ticket_promedio)
    VALUES (CURDATE(), v_total, v_pedidos, v_ticket)
    ON DUPLICATE KEY UPDATE
        total_ventas = v_total,
        cantidad_pedidos = v_pedidos,
        ticket_promedio = v_ticket;
END //

-- 10. Detecta cada noche ventas sin detalles o con total descuadrado.
DROP EVENT IF EXISTS evt_check_data_consistency_nightly //
CREATE EVENT evt_check_data_consistency_nightly
ON SCHEDULE EVERY 1 DAY
STARTS CURRENT_TIMESTAMP
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    INSERT INTO log_inconsistencias (tipo, descripcion, id_referencia)
    SELECT
        'VENTA_SIN_DETALLE',
        CONCAT('La venta #', v.id_venta, ' no tiene detalles registrados.'),
        v.id_venta
    FROM ventas v
    LEFT JOIN detalle_ventas dv ON v.id_venta = dv.id_venta
    WHERE dv.id_detalle IS NULL
      AND v.estado <> 'Cancelado';

    INSERT INTO log_inconsistencias (tipo, descripcion, id_referencia)
    SELECT
        'TOTAL_DESCUADRADO',
        CONCAT('El total de la venta #', v.id_venta, ' no coincide con la suma de detalles.'),
        v.id_venta
    FROM ventas v
    INNER JOIN (
        SELECT id_venta, SUM(cantidad * precio_unitario_congelado) AS suma_detalle
        FROM detalle_ventas
        GROUP BY id_venta
    ) d ON v.id_venta = d.id_venta
    WHERE v.total <> d.suma_detalle
      AND v.estado <> 'Cancelado';
END //

-- 11. Genera diariamente cupones para clientes que cumplen anos hoy.
DROP EVENT IF EXISTS evt_send_birthday_greetings_daily //
CREATE EVENT evt_send_birthday_greetings_daily
ON SCHEDULE EVERY 1 DAY
STARTS CURRENT_TIMESTAMP
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    INSERT IGNORE INTO cupones_cumpleanos (id_cliente, codigo_cupon, descuento_porcentaje, fecha_generacion)
    SELECT
        id_cliente,
        CONCAT('CUMPLE-', YEAR(CURDATE()), '-', id_cliente),
        15.00,
        CURDATE()
    FROM clientes
    WHERE activo = TRUE
      AND fecha_nacimiento IS NOT NULL
      AND MONTH(fecha_nacimiento) = MONTH(CURDATE())
      AND DAY(fecha_nacimiento) = DAY(CURDATE());
END //

-- 12. Actualiza cada hora el ranking de productos en ranking_productos.
DROP EVENT IF EXISTS evt_update_product_rankings_hourly //
CREATE EVENT evt_update_product_rankings_hourly
ON SCHEDULE EVERY 1 HOUR
STARTS CURRENT_TIMESTAMP
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    TRUNCATE TABLE ranking_productos;

    INSERT INTO ranking_productos (id_producto, unidades_vendidas, ingresos_totales, posicion, fecha_actualizacion)
    SELECT
        p.id_producto,
        COALESCE(SUM(CASE WHEN v.estado <> 'Cancelado' THEN dv.cantidad ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN v.estado <> 'Cancelado' THEN dv.cantidad * dv.precio_unitario_congelado ELSE 0 END), 0.00),
        ROW_NUMBER() OVER (
            ORDER BY COALESCE(SUM(CASE WHEN v.estado <> 'Cancelado' THEN dv.cantidad * dv.precio_unitario_congelado ELSE 0 END), 0.00) DESC,
                     p.id_producto ASC
        ),
        NOW()
    FROM productos p
    LEFT JOIN detalle_ventas dv ON p.id_producto = dv.id_producto
    LEFT JOIN ventas v ON dv.id_venta = v.id_venta
    WHERE p.eliminado = FALSE
    GROUP BY p.id_producto;
END //

-- 13. Realiza diariamente un respaldo logico de las tablas criticas.
DROP EVENT IF EXISTS evt_backup_critical_tables_daily //
CREATE EVENT evt_backup_critical_tables_daily
ON SCHEDULE EVERY 1 DAY
STARTS (CURRENT_DATE + INTERVAL 1 DAY + INTERVAL 3 HOUR)
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    DROP TABLE IF EXISTS backup_productos;
    CREATE TABLE backup_productos LIKE productos;
    INSERT INTO backup_productos SELECT * FROM productos;

    DROP TABLE IF EXISTS backup_clientes;
    CREATE TABLE backup_clientes LIKE clientes;
    INSERT INTO backup_clientes SELECT * FROM clientes;

    DROP TABLE IF EXISTS backup_ventas;
    CREATE TABLE backup_ventas LIKE ventas;
    INSERT INTO backup_ventas SELECT * FROM ventas;

    DROP TABLE IF EXISTS backup_detalle_ventas;
    CREATE TABLE backup_detalle_ventas LIKE detalle_ventas;
    INSERT INTO backup_detalle_ventas SELECT * FROM detalle_ventas;
END //

-- 14. Vacia diariamente los carritos abandonados hace mas de 72 horas.
DROP EVENT IF EXISTS evt_clear_abandoned_carts_daily //
CREATE EVENT evt_clear_abandoned_carts_daily
ON SCHEDULE EVERY 1 DAY
STARTS (CURRENT_DATE + INTERVAL 1 DAY + INTERVAL 2 HOUR)
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    DELETE cd
      FROM carrito_detalle cd
      INNER JOIN carrito c ON cd.id_carrito = c.id_carrito
     WHERE cd.id_carrito_detalle > 0
       AND c.fecha_actualizacion < DATE_SUB(NOW(), INTERVAL 72 HOUR);
END //

-- 15. Calcula y guarda los KPIs mensuales en kpis_mensuales.
DROP EVENT IF EXISTS evt_calculate_monthly_kpis //
CREATE EVENT evt_calculate_monthly_kpis
ON SCHEDULE EVERY 1 MONTH
STARTS CURRENT_TIMESTAMP
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    DECLARE v_anio SMALLINT DEFAULT YEAR(CURDATE());
    DECLARE v_mes TINYINT DEFAULT MONTH(CURDATE());
    DECLARE v_ingresos DECIMAL(14,2) DEFAULT 0.00;
    DECLARE v_pedidos INT DEFAULT 0;
    DECLARE v_clientes_nuevos INT DEFAULT 0;
    DECLARE v_ticket DECIMAL(12,2) DEFAULT 0.00;

    SELECT
        COALESCE(SUM(total), 0.00),
        COUNT(id_venta),
        COALESCE(ROUND(AVG(total), 2), 0.00)
      INTO v_ingresos, v_pedidos, v_ticket
      FROM ventas
     WHERE YEAR(fecha_venta) = v_anio
       AND MONTH(fecha_venta) = v_mes
       AND estado <> 'Cancelado';

    SELECT COUNT(*)
      INTO v_clientes_nuevos
      FROM clientes
     WHERE YEAR(fecha_registro) = v_anio
       AND MONTH(fecha_registro) = v_mes;

    INSERT INTO kpis_mensuales (anio, mes, ingresos_totales, total_pedidos, clientes_nuevos, ticket_promedio)
    VALUES (v_anio, v_mes, v_ingresos, v_pedidos, v_clientes_nuevos, v_ticket)
    ON DUPLICATE KEY UPDATE
        ingresos_totales = v_ingresos,
        total_pedidos = v_pedidos,
        clientes_nuevos = v_clientes_nuevos,
        ticket_promedio = v_ticket,
        fecha_calculo = CURRENT_TIMESTAMP;
END //

-- 16. Actualiza cada noche la vista materializada simulada de ventas por categoria.
DROP EVENT IF EXISTS evt_refresh_materialized_views_nightly //
CREATE EVENT evt_refresh_materialized_views_nightly
ON SCHEDULE EVERY 1 DAY
STARTS CURRENT_TIMESTAMP
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    TRUNCATE TABLE mv_resumen_ventas_categoria;

    INSERT INTO mv_resumen_ventas_categoria (id_categoria, categoria, total_unidades_vendidas, ingresos_totales, ultima_actualizacion)
    SELECT
        cat.id_categoria,
        cat.nombre,
        COALESCE(SUM(CASE WHEN v.estado <> 'Cancelado' THEN dv.cantidad ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN v.estado <> 'Cancelado' THEN dv.cantidad * dv.precio_unitario_congelado ELSE 0 END), 0.00),
        NOW()
    FROM categorias cat
    LEFT JOIN productos p ON cat.id_categoria = p.id_categoria
    LEFT JOIN detalle_ventas dv ON p.id_producto = dv.id_producto
    LEFT JOIN ventas v ON dv.id_venta = v.id_venta
    GROUP BY cat.id_categoria, cat.nombre;
END //

-- 17. Registra semanalmente el tamano de la base de datos en MB.
DROP EVENT IF EXISTS evt_log_database_size_weekly //
CREATE EVENT evt_log_database_size_weekly
ON SCHEDULE EVERY 1 WEEK
STARTS CURRENT_TIMESTAMP
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    INSERT INTO log_tamano_bd (nombre_bd, tamano_mb)
    SELECT
        'E_commerce',
        COALESCE(ROUND(SUM(data_length + index_length) / 1024 / 1024, 2), 0.00)
    FROM information_schema.tables
    WHERE LOWER(table_schema) = 'e_commerce';
END //

-- 18. Detecta cada hora clientes con multiples pagos rechazados o pedidos cancelados.
DROP EVENT IF EXISTS evt_detect_fraudulent_activity_hourly //
CREATE EVENT evt_detect_fraudulent_activity_hourly
ON SCHEDULE EVERY 1 HOUR
STARTS CURRENT_TIMESTAMP
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    INSERT INTO alertas_fraude (id_cliente, motivo, cantidad_intentos)
    SELECT
        v.id_cliente,
        'Multiples pagos rechazados o pedidos cancelados en la ultima hora',
        COUNT(*) AS intentos
    FROM ventas v
    LEFT JOIN pagos pg ON v.id_venta = pg.id_venta
    WHERE (pg.estado = 'Rechazado' AND pg.fecha_pago >= DATE_SUB(NOW(), INTERVAL 1 HOUR))
       OR (v.estado = 'Cancelado' AND v.fecha_venta >= DATE_SUB(NOW(), INTERVAL 1 HOUR))
    GROUP BY v.id_cliente
    HAVING COUNT(*) >= 3;
END //

-- 19. Genera mensualmente el reporte de rendimiento de proveedores.
DROP EVENT IF EXISTS evt_generate_supplier_performance_report_monthly //
CREATE EVENT evt_generate_supplier_performance_report_monthly
ON SCHEDULE EVERY 1 MONTH
STARTS CURRENT_TIMESTAMP
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    DELETE FROM reporte_proveedores_mensual
     WHERE id_reporte > 0
       AND anio = YEAR(CURDATE())
       AND mes = MONTH(CURDATE());

    INSERT INTO reporte_proveedores_mensual (id_proveedor, anio, mes, unidades_vendidas, ingresos_generados)
    SELECT
        pr.id_proveedor,
        YEAR(CURDATE()),
        MONTH(CURDATE()),
        COALESCE(SUM(dv.cantidad), 0),
        COALESCE(SUM(dv.cantidad * dv.precio_unitario_congelado), 0.00)
    FROM proveedores pr
    LEFT JOIN productos p ON pr.id_proveedor = p.id_proveedor
    LEFT JOIN detalle_ventas dv ON p.id_producto = dv.id_producto
    LEFT JOIN ventas v
      ON dv.id_venta = v.id_venta
     AND v.estado <> 'Cancelado'
     AND YEAR(v.fecha_venta) = YEAR(CURDATE())
     AND MONTH(v.fecha_venta) = MONTH(CURDATE())
    GROUP BY pr.id_proveedor;
END //

-- 20. Purga semanalmente productos marcados como eliminados hace mas de 30 dias.
DROP EVENT IF EXISTS evt_purge_soft_deleted_records_weekly //
CREATE EVENT evt_purge_soft_deleted_records_weekly
ON SCHEDULE EVERY 1 WEEK
STARTS (CURRENT_DATE + INTERVAL 1 WEEK + INTERVAL 3 HOUR)
ON COMPLETION PRESERVE
ENABLE
DO
BEGIN
    DELETE FROM productos
     WHERE id_producto > 0
       AND eliminado = TRUE
       AND fecha_eliminacion IS NOT NULL
       AND fecha_eliminacion < DATE_SUB(NOW(), INTERVAL 30 DAY)
       AND NOT EXISTS (
           SELECT 1
             FROM detalle_ventas dv
            WHERE dv.id_producto = productos.id_producto
       );
END //

DELIMITER ;

-- Verificacion rapida de planificador y eventos creados
SHOW VARIABLES LIKE 'event_scheduler';
SHOW EVENTS FROM E_commerce;
