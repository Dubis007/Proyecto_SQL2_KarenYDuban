-- Codigo sql de triggers o disparadores (DDL).
-- Se implementan 20 triggers para automatizar procesos y garantizar la integridad de los datos.

USE E_commerce;

CREATE TABLE IF NOT EXISTS log_cambios_precio (
    id_log INT AUTO_INCREMENT PRIMARY KEY,
    id_producto INT NOT NULL,
    precio_anterior DECIMAL(10,2) NOT NULL,
    precio_nuevo DECIMAL(10,2) NOT NULL,
    usuario VARCHAR(100) NOT NULL,
    fecha_cambio DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

DELIMITER //

-- 1. Guarda un log cada vez que cambia el precio de un producto.
DROP TRIGGER IF EXISTS trg_audit_precio_producto_after_update //
CREATE TRIGGER trg_audit_precio_producto_after_update
AFTER UPDATE ON productos
FOR EACH ROW
BEGIN
    IF OLD.precio <> NEW.precio THEN
        INSERT INTO log_cambios_precio (id_producto, precio_anterior, precio_nuevo, usuario)
        VALUES (NEW.id_producto, OLD.precio, NEW.precio, USER());
    END IF;
END //

-- 2. Verifica que el producto este activo y con stock suficiente antes de registrar detalle de venta.
DROP TRIGGER IF EXISTS trg_check_stock_before_insert_venta //
CREATE TRIGGER trg_check_stock_before_insert_venta
BEFORE INSERT ON detalle_ventas
FOR EACH ROW
BEGIN
    DECLARE v_stock INT DEFAULT NULL;
    DECLARE v_activo BOOLEAN DEFAULT FALSE;
    DECLARE v_eliminado BOOLEAN DEFAULT TRUE;

    SELECT stock, activo, eliminado
      INTO v_stock, v_activo, v_eliminado
      FROM productos
     WHERE id_producto = NEW.id_producto;

    IF v_stock IS NULL OR v_eliminado = TRUE OR v_activo = FALSE THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Error: El producto no existe o no esta disponible para la venta.';
    END IF;

    IF v_stock < NEW.cantidad THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Error: Stock insuficiente para registrar la venta.';
    END IF;
END //

-- 3. Decrementa el stock del producto y registra el movimiento despues de insertar un detalle de venta.
DROP TRIGGER IF EXISTS trg_update_stock_after_insert_venta //
CREATE TRIGGER trg_update_stock_after_insert_venta
AFTER INSERT ON detalle_ventas
FOR EACH ROW
BEGIN
    DECLARE v_estado VARCHAR(50);

    SELECT estado
      INTO v_estado
      FROM ventas
     WHERE id_venta = NEW.id_venta;

    IF v_estado <> 'Cancelado' THEN
        UPDATE productos
           SET stock = stock - NEW.cantidad
         WHERE id_producto = NEW.id_producto;

        INSERT INTO movimientos_stock (id_producto, cantidad_cambio, tipo_movimiento, motivo)
        VALUES (NEW.id_producto, -NEW.cantidad, 'Salida', CONCAT('Venta #', NEW.id_venta));
    END IF;
END //

-- 4. Impide eliminar una categoria si tiene productos asociados.
DROP TRIGGER IF EXISTS trg_prevent_delete_categoria_with_products //
CREATE TRIGGER trg_prevent_delete_categoria_with_products
BEFORE DELETE ON categorias
FOR EACH ROW
BEGIN
    DECLARE v_total INT DEFAULT 0;

    SELECT COUNT(*)
      INTO v_total
      FROM productos
     WHERE id_categoria = OLD.id_categoria;

    IF v_total > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Error: No se puede eliminar la categoria porque tiene productos asociados.';
    END IF;
END //

-- 5. Registra en log_clientes cada vez que se crea un nuevo cliente.
DROP TRIGGER IF EXISTS trg_log_new_customer_after_insert //
CREATE TRIGGER trg_log_new_customer_after_insert
AFTER INSERT ON clientes
FOR EACH ROW
BEGIN
    INSERT INTO log_clientes (id_cliente, accion, detalle)
    VALUES (
        NEW.id_cliente,
        'INSERT',
        CONCAT('Nuevo cliente registrado: ', NEW.nombre, ' ', NEW.apellido, ' (', NEW.email, ')')
    );
END //

-- 6. Actualiza total_gastado en clientes al actualizar el total o estado de una venta.
DROP TRIGGER IF EXISTS trg_update_total_gastado_cliente //
CREATE TRIGGER trg_update_total_gastado_cliente
AFTER UPDATE ON ventas
FOR EACH ROW
BEGIN
    IF OLD.total <> NEW.total OR OLD.estado <> NEW.estado OR OLD.id_cliente <> NEW.id_cliente THEN
        UPDATE clientes
           SET total_gastado = (
               SELECT COALESCE(SUM(total), 0.00)
                 FROM ventas
                WHERE id_cliente = NEW.id_cliente
                  AND estado <> 'Cancelado'
           )
         WHERE id_cliente = NEW.id_cliente;

        IF OLD.id_cliente <> NEW.id_cliente THEN
            UPDATE clientes
               SET total_gastado = (
                   SELECT COALESCE(SUM(total), 0.00)
                     FROM ventas
                    WHERE id_cliente = OLD.id_cliente
                      AND estado <> 'Cancelado'
               )
             WHERE id_cliente = OLD.id_cliente;
        END IF;
    END IF;
END //

-- 7. Actualiza automaticamente fecha_modificacion al editar un producto.
DROP TRIGGER IF EXISTS trg_set_fecha_modificacion_producto //
CREATE TRIGGER trg_set_fecha_modificacion_producto
BEFORE UPDATE ON productos
FOR EACH ROW
BEGIN
    SET NEW.fecha_modificacion = CURRENT_TIMESTAMP;
END //

-- 8. Impide que el stock de un producto se actualice a un valor negativo.
DROP TRIGGER IF EXISTS trg_prevent_negative_stock //
CREATE TRIGGER trg_prevent_negative_stock
BEFORE UPDATE ON productos
FOR EACH ROW
BEGIN
    IF NEW.stock < 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Error: El stock de un producto no puede ser negativo.';
    END IF;
END //

-- 9. Convierte a mayuscula la primera letra de nombre y apellido al insertar un cliente.
DROP TRIGGER IF EXISTS trg_capitalize_nombre_cliente //
CREATE TRIGGER trg_capitalize_nombre_cliente
BEFORE INSERT ON clientes
FOR EACH ROW
BEGIN
    IF NEW.nombre IS NOT NULL AND CHAR_LENGTH(TRIM(NEW.nombre)) > 0 THEN
        SET NEW.nombre = CONCAT(
            UPPER(LEFT(TRIM(NEW.nombre), 1)),
            LOWER(SUBSTRING(TRIM(NEW.nombre), 2))
        );
    END IF;

    IF NEW.apellido IS NOT NULL AND CHAR_LENGTH(TRIM(NEW.apellido)) > 0 THEN
        SET NEW.apellido = CONCAT(
            UPPER(LEFT(TRIM(NEW.apellido), 1)),
            LOWER(SUBSTRING(TRIM(NEW.apellido), 2))
        );
    END IF;
END //

-- 10. Recalcula el total de la venta si se modifica un detalle de venta.
DROP TRIGGER IF EXISTS trg_recalculate_total_venta_on_detalle_change //
CREATE TRIGGER trg_recalculate_total_venta_on_detalle_change
AFTER UPDATE ON detalle_ventas
FOR EACH ROW
BEGIN
    UPDATE ventas
       SET total = (
           SELECT COALESCE(SUM(cantidad * precio_unitario_congelado), 0.00)
             FROM detalle_ventas
            WHERE id_venta = NEW.id_venta
       )
     WHERE id_venta = NEW.id_venta;

    IF OLD.id_venta <> NEW.id_venta THEN
        UPDATE ventas
           SET total = (
               SELECT COALESCE(SUM(cantidad * precio_unitario_congelado), 0.00)
                 FROM detalle_ventas
                WHERE id_venta = OLD.id_venta
           )
         WHERE id_venta = OLD.id_venta;
    END IF;
END //

-- 11. Audita cada cambio de estado de un pedido en log_estado_pedidos.
DROP TRIGGER IF EXISTS trg_log_order_status_change //
CREATE TRIGGER trg_log_order_status_change
AFTER UPDATE ON ventas
FOR EACH ROW
BEGIN
    IF OLD.estado <> NEW.estado THEN
        INSERT INTO log_estado_pedidos (id_venta, estado_anterior, estado_nuevo, usuario)
        VALUES (NEW.id_venta, OLD.estado, NEW.estado, USER());
    END IF;
END //

-- 12. Impide que el precio de un producto se actualice a cero o a un valor negativo.
DROP TRIGGER IF EXISTS trg_prevent_price_zero_or_less //
CREATE TRIGGER trg_prevent_price_zero_or_less
BEFORE UPDATE ON productos
FOR EACH ROW
BEGIN
    IF NEW.precio <= 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Error: El precio del producto debe ser mayor que cero.';
    END IF;
END //

-- 13. Inserta una alerta en alertas_stock cuando el stock baja del umbral minimo.
DROP TRIGGER IF EXISTS trg_send_stock_alert_on_low_stock //
CREATE TRIGGER trg_send_stock_alert_on_low_stock
AFTER UPDATE ON productos
FOR EACH ROW
BEGIN
    IF NEW.stock < NEW.stock_minimo AND (OLD.stock >= OLD.stock_minimo OR NEW.stock < OLD.stock) THEN
        INSERT INTO alertas_stock (id_producto, stock_actual, stock_minimo, mensaje)
        VALUES (
            NEW.id_producto,
            NEW.stock,
            NEW.stock_minimo,
            CONCAT('Alerta de stock bajo en ', NEW.nombre, ' (actual: ', NEW.stock, ', minimo: ', NEW.stock_minimo, ')')
        );
    END IF;
END //

-- 14. Archiva una venta en ventas_archivo antes de eliminarla de ventas.
DROP TRIGGER IF EXISTS trg_archive_deleted_venta //
CREATE TRIGGER trg_archive_deleted_venta
BEFORE DELETE ON ventas
FOR EACH ROW
BEGIN
    INSERT INTO ventas_archivo (id_venta_original, id_cliente, id_sucursal, fecha_venta, estado, total)
    VALUES (OLD.id_venta, OLD.id_cliente, OLD.id_sucursal, OLD.fecha_venta, OLD.estado, OLD.total);
END //

-- 15. Valida el formato del correo electronico antes de insertar un cliente.
DROP TRIGGER IF EXISTS trg_validate_email_format_on_customer //
CREATE TRIGGER trg_validate_email_format_on_customer
BEFORE INSERT ON clientes
FOR EACH ROW
BEGIN
    IF NEW.email IS NULL OR NEW.email NOT REGEXP '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Error: El formato del correo electronico del cliente no es valido.';
    END IF;
END //

-- 16. Actualiza la fecha del ultimo pedido del cliente al registrar una nueva venta.
DROP TRIGGER IF EXISTS trg_update_last_order_date_customer //
CREATE TRIGGER trg_update_last_order_date_customer
AFTER INSERT ON ventas
FOR EACH ROW
BEGIN
    IF NEW.estado <> 'Cancelado' THEN
        UPDATE clientes
           SET fecha_ultimo_pedido = CASE
               WHEN fecha_ultimo_pedido IS NULL OR NEW.fecha_venta > fecha_ultimo_pedido THEN NEW.fecha_venta
               ELSE fecha_ultimo_pedido
           END
         WHERE id_cliente = NEW.id_cliente;
    END IF;
END //

-- 17. Impide que un cliente se referencie a si mismo al actualizar id_referido_por.
DROP TRIGGER IF EXISTS trg_prevent_self_referral //
CREATE TRIGGER trg_prevent_self_referral
BEFORE UPDATE ON clientes
FOR EACH ROW
BEGIN
    IF NEW.id_referido_por IS NOT NULL AND NEW.id_referido_por = NEW.id_cliente THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Error: Un cliente no puede referenciarse a si mismo.';
    END IF;
END //

-- 18. Audita cambios de permisos registrados en permisos_sistema dentro de log_permisos.
DROP TRIGGER IF EXISTS trg_log_permission_changes //
CREATE TRIGGER trg_log_permission_changes
AFTER INSERT ON permisos_sistema
FOR EACH ROW
BEGIN
    INSERT INTO log_permisos (usuario_bd, accion, detalle, usuario_responsable)
    VALUES (
        NEW.usuario_bd,
        'ASIGNACION',
        CONCAT('Rol: ', NEW.rol_asignado, ' | Objeto: ', NEW.objeto, ' | Permiso: ', NEW.tipo_permiso),
        USER()
    );
END //

-- 19. Asigna la categoria "General" si se inserta un producto sin categoria.
DROP TRIGGER IF EXISTS trg_assign_default_category_on_null //
CREATE TRIGGER trg_assign_default_category_on_null
BEFORE INSERT ON productos
FOR EACH ROW
BEGIN
    DECLARE v_id_general INT DEFAULT NULL;

    IF NEW.id_categoria IS NULL THEN
        SELECT id_categoria
          INTO v_id_general
          FROM categorias
         WHERE nombre = 'General'
         LIMIT 1;

        IF v_id_general IS NULL THEN
            INSERT INTO categorias (nombre, descripcion)
            VALUES ('General', 'Categoria general por defecto');
            SET v_id_general = LAST_INSERT_ID();
        END IF;

        SET NEW.id_categoria = v_id_general;
    END IF;
END //

-- 20. Mantiene actualizado el contador total_productos de cada categoria al insertar un producto.
DROP TRIGGER IF EXISTS trg_update_producto_count_in_categoria //
CREATE TRIGGER trg_update_producto_count_in_categoria
AFTER INSERT ON productos
FOR EACH ROW
BEGIN
    IF NEW.id_categoria IS NOT NULL THEN
        UPDATE categorias
           SET total_productos = (
               SELECT COUNT(*)
                 FROM productos
                WHERE id_categoria = NEW.id_categoria
                  AND eliminado = FALSE
           )
         WHERE id_categoria = NEW.id_categoria;
    END IF;
END //

DELIMITER ;

-- Verificacion rapida de triggers creados
SHOW TRIGGERS FROM E_commerce;
