-- Codigo sql de procedimientos almacenados (DDL).
-- Se implementan 20 procedimientos para operaciones complejas y transaccionales.

USE E_commerce;

CREATE TABLE IF NOT EXISTS notificaciones_externas (
    id_notificacion INT AUTO_INCREMENT PRIMARY KEY,
    id_venta INT NOT NULL,
    evento VARCHAR(100) NOT NULL,
    mensaje VARCHAR(255) NOT NULL,
    estado_envio ENUM('Pendiente', 'Enviado') NOT NULL DEFAULT 'Pendiente',
    fecha_creacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

DELIMITER //

-- 1. Procesa una nueva venta de forma transaccional validando stock y promocion.
DROP PROCEDURE IF EXISTS sp_RealizarNuevaVenta //
CREATE PROCEDURE sp_RealizarNuevaVenta(
    IN p_id_cliente INT, IN p_id_sucursal INT, IN p_id_producto INT,
    IN p_cantidad INT, IN p_id_promocion INT, OUT p_id_venta INT
)
BEGIN
    DECLARE v_precio DECIMAL(10,2);
    DECLARE v_descuento DECIMAL(5,2) DEFAULT 0.00;
    DECLARE v_precio_final DECIMAL(10,2);
    DECLARE v_total DECIMAL(12,2);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

    IF COALESCE(p_cantidad, 0) <= 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: La cantidad debe ser mayor que cero.';
    END IF;

    IF p_id_promocion IS NOT NULL THEN
        SELECT COALESCE(MAX(descuento_porcentaje), 0.00) INTO v_descuento
          FROM promociones
         WHERE id_promocion = p_id_promocion AND activo = TRUE AND NOW() BETWEEN fecha_inicio AND fecha_fin;
    END IF;

    START TRANSACTION;
    SELECT precio INTO v_precio FROM productos WHERE id_producto = p_id_producto FOR UPDATE;
    SET v_precio_final = fn_AplicarDescuento(v_precio, v_descuento);
    SET v_total = ROUND(v_precio_final * p_cantidad, 2);

    INSERT INTO ventas (id_cliente, id_sucursal, id_promocion, estado, total)
    VALUES (p_id_cliente, p_id_sucursal, p_id_promocion, 'Pendiente de Pago', 0.00);
    SET p_id_venta = LAST_INSERT_ID();

    INSERT INTO detalle_ventas (id_venta, id_producto, cantidad, precio_unitario_congelado)
    VALUES (p_id_venta, p_id_producto, p_cantidad, v_precio_final);

    UPDATE ventas SET total = v_total WHERE id_venta = p_id_venta;
    COMMIT;
END //

-- 2. Inserta un nuevo producto con sus atributos iniciales y movimiento de stock.
DROP PROCEDURE IF EXISTS sp_AgregarNuevoProducto //
CREATE PROCEDURE sp_AgregarNuevoProducto(
    IN p_id_categoria INT, IN p_id_proveedor INT, IN p_nombre VARCHAR(150),
    IN p_descripcion TEXT, IN p_precio DECIMAL(10,2), IN p_costo DECIMAL(10,2),
    IN p_stock INT, IN p_stock_minimo INT, IN p_sku VARCHAR(50),
    IN p_peso DECIMAL(8,2), IN p_ubicacion VARCHAR(50)
)
BEGIN
    DECLARE v_sku VARCHAR(50);
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

    SET v_sku = COALESCE(NULLIF(TRIM(p_sku), ''), fn_GenerarSKU(p_nombre, COALESCE(p_id_categoria, 1)));

    START TRANSACTION;
    INSERT INTO productos (id_categoria, id_proveedor, nombre, descripcion, precio, costo, stock, stock_minimo, sku, peso, ubicacion)
    VALUES (p_id_categoria, p_id_proveedor, TRIM(p_nombre), p_descripcion, p_precio, p_costo, COALESCE(p_stock, 0), COALESCE(p_stock_minimo, 5), v_sku, COALESCE(p_peso, 0.50), p_ubicacion);
    SET v_id = LAST_INSERT_ID();

    IF COALESCE(p_stock, 0) > 0 THEN
        INSERT INTO movimientos_stock (id_producto, cantidad_cambio, tipo_movimiento, motivo)
        VALUES (v_id, p_stock, 'Entrada', 'Stock inicial de producto nuevo');
    END IF;
    COMMIT;
END //

-- 3. Actualiza la direccion de un cliente en clientes y direcciones_envio.
DROP PROCEDURE IF EXISTS sp_ActualizarDireccionCliente //
CREATE PROCEDURE sp_ActualizarDireccionCliente(
    IN p_id_cliente INT, IN p_direccion TEXT, IN p_ciudad VARCHAR(100), IN p_region VARCHAR(100)
)
BEGIN
    DECLARE v_id_dir INT DEFAULT NULL;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

    START TRANSACTION;
    UPDATE clientes SET direccion_envio = p_direccion, ciudad = p_ciudad, region = p_region WHERE id_cliente = p_id_cliente;

    SELECT id_direccion INTO v_id_dir FROM direcciones_envio WHERE id_cliente = p_id_cliente AND es_principal = TRUE LIMIT 1;
    IF v_id_dir IS NOT NULL THEN
        UPDATE direcciones_envio SET direccion = p_direccion, ciudad = p_ciudad, region = p_region WHERE id_direccion = v_id_dir;
    ELSE
        INSERT INTO direcciones_envio (id_cliente, direccion, ciudad, region, es_principal) VALUES (p_id_cliente, p_direccion, p_ciudad, p_region, TRUE);
    END IF;

    INSERT INTO log_clientes (id_cliente, accion, detalle) VALUES (p_id_cliente, 'UPDATE_DIRECCION', CONCAT(p_direccion, ' - ', COALESCE(p_ciudad, '')));
    COMMIT;
END //

-- 4. Gestiona la devolucion de un producto, ajusta stock y genera credito.
DROP PROCEDURE IF EXISTS sp_ProcesarDevolucion //
CREATE PROCEDURE sp_ProcesarDevolucion(
    IN p_id_venta INT, IN p_id_producto INT, IN p_cantidad INT, IN p_motivo VARCHAR(255)
)
BEGIN
    DECLARE v_estado VARCHAR(50);
    DECLARE v_comprada INT DEFAULT 0;
    DECLARE v_devuelta INT DEFAULT 0;
    DECLARE v_precio DECIMAL(10,2) DEFAULT 0.00;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

    SELECT v.estado, SUM(dv.cantidad), MAX(dv.precio_unitario_congelado)
      INTO v_estado, v_comprada, v_precio
      FROM ventas v INNER JOIN detalle_ventas dv ON v.id_venta = dv.id_venta
     WHERE v.id_venta = p_id_venta AND dv.id_producto = p_id_producto
     GROUP BY v.estado;

    SELECT COALESCE(SUM(cantidad), 0) INTO v_devuelta FROM devoluciones WHERE id_venta = p_id_venta AND id_producto = p_id_producto;

    IF v_estado IS NULL OR v_estado = 'Cancelado' OR p_cantidad <= 0 OR p_cantidad > (v_comprada - v_devuelta) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: Venta invalida o cantidad a devolver supera lo disponible.';
    END IF;

    START TRANSACTION;
    INSERT INTO devoluciones (id_venta, id_producto, cantidad, motivo, credito_generado)
    VALUES (p_id_venta, p_id_producto, p_cantidad, p_motivo, ROUND(p_cantidad * v_precio, 2));

    UPDATE productos SET stock = stock + p_cantidad WHERE id_producto = p_id_producto;
    INSERT INTO movimientos_stock (id_producto, cantidad_cambio, tipo_movimiento, motivo)
    VALUES (p_id_producto, p_cantidad, 'Devolucion', CONCAT('Devolucion venta #', p_id_venta, ': ', p_motivo));
    COMMIT;
END //

-- 5. Devuelve el historial completo de compras de un cliente.
DROP PROCEDURE IF EXISTS sp_ObtenerHistorialComprasCliente //
CREATE PROCEDURE sp_ObtenerHistorialComprasCliente(IN p_id_cliente INT)
BEGIN
    SELECT v.id_venta, v.fecha_venta, v.estado, s.nombre AS sucursal,
           p.nombre AS producto, dv.cantidad, dv.precio_unitario_congelado,
           (dv.cantidad * dv.precio_unitario_congelado) AS subtotal, v.total AS total_venta
      FROM ventas v
      INNER JOIN sucursales s ON v.id_sucursal = s.id_sucursal
      INNER JOIN detalle_ventas dv ON v.id_venta = dv.id_venta
      INNER JOIN productos p ON dv.id_producto = p.id_producto
     WHERE v.id_cliente = p_id_cliente
     ORDER BY v.fecha_venta DESC;
END //

-- 6. Ajusta manualmente el stock de un producto y registra el motivo.
DROP PROCEDURE IF EXISTS sp_AjustarNivelStock //
CREATE PROCEDURE sp_AjustarNivelStock(IN p_id_producto INT, IN p_cantidad_cambio INT, IN p_motivo VARCHAR(255))
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

    IF p_cantidad_cambio = 0 OR TRIM(COALESCE(p_motivo, '')) = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: Cantidad o motivo de ajuste no valido.';
    END IF;

    START TRANSACTION;
    UPDATE productos SET stock = stock + p_cantidad_cambio WHERE id_producto = p_id_producto;
    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: Producto no encontrado.';
    END IF;
    INSERT INTO movimientos_stock (id_producto, cantidad_cambio, tipo_movimiento, motivo)
    VALUES (p_id_producto, p_cantidad_cambio, 'Ajuste', p_motivo);
    COMMIT;
END //

-- 7. Anonimiza los datos de un cliente sin borrarlo para mantener integridad referencial.
DROP PROCEDURE IF EXISTS sp_EliminarClienteDeFormaSegura //
CREATE PROCEDURE sp_EliminarClienteDeFormaSegura(IN p_id_cliente INT)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

    START TRANSACTION;
    UPDATE clientes
       SET nombre = 'Usuario', apellido = CONCAT('Anonimo_', p_id_cliente),
           email = CONCAT('anonimo_', p_id_cliente, '@eliminado.local'),
           contrasena = 'ANONIMIZADO', direccion_envio = 'DATOS ELIMINADOS',
           ciudad = NULL, region = NULL, fecha_nacimiento = NULL, activo = FALSE
     WHERE id_cliente = p_id_cliente;
    IF ROW_COUNT() = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: Cliente no encontrado.';
    END IF;

    DELETE FROM direcciones_envio WHERE id_direccion > 0 AND id_cliente = p_id_cliente;
    INSERT INTO log_clientes (id_cliente, accion, detalle) VALUES (p_id_cliente, 'ANONIMIZACION', 'Cliente anonimizado de forma segura');
    COMMIT;
END //

-- 8. Aplica un porcentaje de descuento a los productos activos de una categoria.
DROP PROCEDURE IF EXISTS sp_AplicarDescuentoPorCategoria //
CREATE PROCEDURE sp_AplicarDescuentoPorCategoria(IN p_id_categoria INT, IN p_porcentaje DECIMAL(5,2))
BEGIN
    IF COALESCE(p_porcentaje, 0) <= 0 OR p_porcentaje >= 100 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: Descuento debe estar entre 0.01 y 99.99.';
    END IF;

    UPDATE productos
       SET precio = GREATEST(fn_AplicarDescuento(precio, p_porcentaje), 0.01)
     WHERE id_producto > 0 AND id_categoria = p_id_categoria AND eliminado = FALSE AND activo = TRUE;
END //

-- 9. Genera un reporte de ventas completo para un mes y ano dados.
DROP PROCEDURE IF EXISTS sp_GenerarReporteMensualVentas //
CREATE PROCEDURE sp_GenerarReporteMensualVentas(IN p_anio SMALLINT, IN p_mes TINYINT)
BEGIN
    SELECT p_anio AS anio, p_mes AS mes,
           COUNT(CASE WHEN estado <> 'Cancelado' THEN 1 END) AS ventas_validas,
           COALESCE(SUM(CASE WHEN estado <> 'Cancelado' THEN total ELSE 0 END), 0.00) AS ingresos_totales,
           COALESCE(ROUND(AVG(CASE WHEN estado <> 'Cancelado' THEN total END), 2), 0.00) AS ticket_promedio
      FROM ventas
     WHERE YEAR(fecha_venta) = p_anio AND MONTH(fecha_venta) = p_mes;

    SELECT cat.nombre AS categoria, p.nombre AS producto,
           SUM(dv.cantidad) AS unidades, SUM(dv.cantidad * dv.precio_unitario_congelado) AS ingresos
      FROM ventas v
      INNER JOIN detalle_ventas dv ON v.id_venta = dv.id_venta
      INNER JOIN productos p ON dv.id_producto = p.id_producto
      LEFT JOIN categorias cat ON p.id_categoria = cat.id_categoria
     WHERE YEAR(v.fecha_venta) = p_anio AND MONTH(v.fecha_venta) = p_mes AND v.estado <> 'Cancelado'
     GROUP BY cat.nombre, p.nombre
     ORDER BY ingresos DESC;
END //

-- 10. Cambia el estado de un pedido y registra notificacion externa.
DROP PROCEDURE IF EXISTS sp_CambiarEstadoPedido //
CREATE PROCEDURE sp_CambiarEstadoPedido(IN p_id_venta INT, IN p_nuevo_estado VARCHAR(50))
BEGIN
    DECLARE v_estado_actual VARCHAR(50);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

    START TRANSACTION;
    SELECT estado INTO v_estado_actual FROM ventas WHERE id_venta = p_id_venta FOR UPDATE;
    IF v_estado_actual IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: Venta no encontrada.';
    END IF;

    IF p_nuevo_estado = 'Cancelado' AND v_estado_actual <> 'Cancelado' THEN
        UPDATE productos p INNER JOIN detalle_ventas dv ON p.id_producto = dv.id_producto
           SET p.stock = p.stock + dv.cantidad
         WHERE p.id_producto > 0 AND dv.id_venta = p_id_venta;

        INSERT INTO movimientos_stock (id_producto, cantidad_cambio, tipo_movimiento, motivo)
        SELECT id_producto, cantidad, 'Entrada', CONCAT('Reintegro cancelacion venta #', p_id_venta)
          FROM detalle_ventas WHERE id_venta = p_id_venta;
    END IF;

    UPDATE ventas SET estado = p_nuevo_estado WHERE id_venta = p_id_venta;
    INSERT INTO notificaciones_externas (id_venta, evento, mensaje)
    VALUES (p_id_venta, 'CAMBIO_ESTADO_PEDIDO', CONCAT('Pedido #', p_id_venta, ' paso de ', v_estado_actual, ' a ', p_nuevo_estado));
    COMMIT;
END //

-- 11. Registra un nuevo cliente validando que el correo no exista.
DROP PROCEDURE IF EXISTS sp_RegistrarNuevoCliente //
CREATE PROCEDURE sp_RegistrarNuevoCliente(
    IN p_nombre VARCHAR(100), IN p_apellido VARCHAR(100), IN p_email VARCHAR(150),
    IN p_contrasena VARCHAR(255), IN p_direccion TEXT, IN p_ciudad VARCHAR(100),
    IN p_region VARCHAR(100), IN p_fecha_nacimiento DATE, IN p_id_referido_por INT
)
BEGIN
    IF EXISTS (SELECT 1 FROM clientes WHERE LOWER(email) = LOWER(TRIM(p_email))) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: El correo electronico ya esta registrado.';
    END IF;

    INSERT INTO clientes (nombre, apellido, email, contrasena, direccion_envio, ciudad, region, fecha_nacimiento, id_referido_por)
    VALUES (p_nombre, p_apellido, LOWER(TRIM(p_email)), SHA2(p_contrasena, 256), p_direccion, p_ciudad, p_region, p_fecha_nacimiento, p_id_referido_por);
END //

-- 12. Devuelve toda la informacion de un producto con categoria, proveedor y calificacion.
DROP PROCEDURE IF EXISTS sp_ObtenerDetallesProductoCompleto //
CREATE PROCEDURE sp_ObtenerDetallesProductoCompleto(IN p_id_producto INT)
BEGIN
    SELECT p.id_producto, p.sku, p.nombre, p.precio, p.costo, p.stock, p.ubicacion,
           cat.nombre AS categoria, pr.nombre AS proveedor, pr.email_contacto AS email_proveedor,
           COALESCE(ROUND(AVG(r.calificacion), 2), 0.00) AS calificacion_promedio, COUNT(r.id_resena) AS total_resenas
      FROM productos p
      LEFT JOIN categorias cat ON p.id_categoria = cat.id_categoria
      INNER JOIN proveedores pr ON p.id_proveedor = pr.id_proveedor
      LEFT JOIN resenas r ON p.id_producto = r.id_producto
     WHERE p.id_producto = p_id_producto
     GROUP BY p.id_producto, p.sku, p.nombre, p.precio, p.costo, p.stock, p.ubicacion,
              cat.nombre, pr.nombre, pr.email_contacto;
END //

-- 13. Fusiona dos cuentas de cliente duplicadas en una sola cuenta principal.
DROP PROCEDURE IF EXISTS sp_FusionarCuentasCliente //
CREATE PROCEDURE sp_FusionarCuentasCliente(IN p_id_principal INT, IN p_id_duplicado INT)
BEGIN
    DECLARE v_ultima DATETIME;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

    IF p_id_principal = p_id_duplicado THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: Las cuentas deben ser distintas.';
    END IF;

    START TRANSACTION;
    UPDATE ventas SET id_cliente = p_id_principal WHERE id_venta > 0 AND id_cliente = p_id_duplicado;
    UPDATE carrito SET id_cliente = p_id_principal WHERE id_carrito > 0 AND id_cliente = p_id_duplicado;
    UPDATE vistas_productos SET id_cliente = p_id_principal WHERE id_vista > 0 AND id_cliente = p_id_duplicado;
    UPDATE resenas SET id_cliente = p_id_principal WHERE id_resena > 0 AND id_cliente = p_id_duplicado;
    UPDATE direcciones_envio SET id_cliente = p_id_principal, es_principal = FALSE WHERE id_direccion > 0 AND id_cliente = p_id_duplicado;
    UPDATE cupones_cumpleanos SET id_cliente = p_id_principal WHERE id_cupon > 0 AND id_cliente = p_id_duplicado;
    UPDATE clientes SET id_referido_por = CASE WHEN id_cliente = p_id_principal THEN NULL ELSE p_id_principal END
     WHERE id_cliente > 0 AND id_referido_por = p_id_duplicado;

    SELECT MAX(fecha_venta) INTO v_ultima FROM ventas WHERE id_cliente = p_id_principal AND estado <> 'Cancelado';
    UPDATE clientes SET fecha_ultimo_pedido = v_ultima, nivel_lealtad = fn_DeterminarEstadoLealtad(p_id_principal) WHERE id_cliente = p_id_principal;

    DELETE FROM clientes WHERE id_cliente = p_id_duplicado;
    INSERT INTO log_clientes (id_cliente, accion, detalle) VALUES (p_id_principal, 'FUSION_CUENTA', CONCAT('Fusionada cuenta #', p_id_duplicado));
    COMMIT;
END //

-- 14. Asigna o cambia el proveedor de un producto.
DROP PROCEDURE IF EXISTS sp_AsignarProductoAProveedor //
CREATE PROCEDURE sp_AsignarProductoAProveedor(IN p_id_producto INT, IN p_id_proveedor INT)
BEGIN
    UPDATE productos SET id_proveedor = p_id_proveedor WHERE id_producto = p_id_producto;
END //

-- 15. Busca productos con filtros opcionales por texto, categoria, precios y disponibilidad.
DROP PROCEDURE IF EXISTS sp_BuscarProductos //
CREATE PROCEDURE sp_BuscarProductos(
    IN p_texto VARCHAR(150), IN p_id_categoria INT,
    IN p_precio_min DECIMAL(10,2), IN p_precio_max DECIMAL(10,2), IN p_solo_disponibles BOOLEAN
)
BEGIN
    SELECT p.id_producto, p.sku, p.nombre, cat.nombre AS categoria, pr.nombre AS proveedor, p.precio, p.stock
      FROM productos p
      LEFT JOIN categorias cat ON p.id_categoria = cat.id_categoria
      INNER JOIN proveedores pr ON p.id_proveedor = pr.id_proveedor
     WHERE p.eliminado = FALSE
       AND (p_texto IS NULL OR p.nombre LIKE CONCAT('%', p_texto, '%') OR p.descripcion LIKE CONCAT('%', p_texto, '%'))
       AND (p_id_categoria IS NULL OR p.id_categoria = p_id_categoria)
       AND (p_precio_min IS NULL OR p.precio >= p_precio_min)
       AND (p_precio_max IS NULL OR p.precio <= p_precio_max)
       AND (COALESCE(p_solo_disponibles, FALSE) = FALSE OR (p.activo = TRUE AND p.stock > 0))
     ORDER BY p.nombre ASC;
END //

-- 16. Devuelve KPIs clave para el panel de administracion.
DROP PROCEDURE IF EXISTS sp_ObtenerDashboardAdmin //
CREATE PROCEDURE sp_ObtenerDashboardAdmin()
BEGIN
    SELECT
        (SELECT COUNT(*) FROM ventas WHERE DATE(fecha_venta) = CURDATE() AND estado <> 'Cancelado') AS ventas_hoy,
        (SELECT COALESCE(SUM(total), 0.00) FROM ventas WHERE DATE(fecha_venta) = CURDATE() AND estado <> 'Cancelado') AS ingresos_hoy,
        (SELECT COUNT(*) FROM ventas WHERE YEAR(fecha_venta) = YEAR(CURDATE()) AND MONTH(fecha_venta) = MONTH(CURDATE()) AND estado <> 'Cancelado') AS ventas_mes,
        (SELECT COALESCE(SUM(total), 0.00) FROM ventas WHERE YEAR(fecha_venta) = YEAR(CURDATE()) AND MONTH(fecha_venta) = MONTH(CURDATE()) AND estado <> 'Cancelado') AS ingresos_mes,
        (SELECT COUNT(*) FROM clientes WHERE DATE(fecha_registro) = CURDATE()) AS nuevos_clientes_hoy,
        (SELECT COUNT(*) FROM productos WHERE stock < stock_minimo AND eliminado = FALSE) AS productos_bajo_stock,
        (SELECT COUNT(*) FROM ventas WHERE estado IN ('Pendiente de Pago', 'Procesando')) AS pedidos_pendientes;
END //

-- 17. Simula el pago de una venta y actualiza su estado a Pagado.
DROP PROCEDURE IF EXISTS sp_ProcesarPago //
CREATE PROCEDURE sp_ProcesarPago(IN p_id_venta INT, IN p_metodo_pago VARCHAR(20), IN p_monto DECIMAL(12,2))
BEGIN
    DECLARE v_estado VARCHAR(50);
    DECLARE v_total DECIMAL(12,2);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

    START TRANSACTION;
    SELECT estado, total INTO v_estado, v_total FROM ventas WHERE id_venta = p_id_venta FOR UPDATE;
    IF v_estado IS NULL OR v_estado <> 'Pendiente de Pago' OR p_monto IS NULL OR p_monto < v_total THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: Venta no pendiente de pago o monto insuficiente.';
    END IF;

    INSERT INTO pagos (id_venta, monto, metodo_pago, estado) VALUES (p_id_venta, p_monto, p_metodo_pago, 'Aprobado');
    UPDATE ventas SET estado = 'Pagado' WHERE id_venta = p_id_venta;
    COMMIT;
END //

-- 18. Permite anadir una resena y calificacion a un producto comprado por el cliente.
DROP PROCEDURE IF EXISTS sp_AnadirResenaProducto //
CREATE PROCEDURE sp_AnadirResenaProducto(IN p_id_cliente INT, IN p_id_producto INT, IN p_calificacion TINYINT, IN p_comentario TEXT)
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM ventas v INNER JOIN detalle_ventas dv ON v.id_venta = dv.id_venta
         WHERE v.id_cliente = p_id_cliente AND dv.id_producto = p_id_producto AND v.estado <> 'Cancelado'
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: El cliente debe haber comprado el producto para resenarlo.';
    END IF;

    INSERT INTO resenas (id_producto, id_cliente, calificacion, comentario)
    VALUES (p_id_producto, p_id_cliente, p_calificacion, p_comentario);
END //

-- 19. Devuelve productos relacionados segun compras de otros clientes.
DROP PROCEDURE IF EXISTS sp_ObtenerProductosRelacionados //
CREATE PROCEDURE sp_ObtenerProductosRelacionados(IN p_id_producto INT, IN p_limite INT)
BEGIN
    DECLARE v_limite INT DEFAULT 5;
    SET v_limite = GREATEST(COALESCE(p_limite, 5), 1);

    SELECT p.id_producto, p.nombre, p.precio, cat.nombre AS categoria, COUNT(DISTINCT dv2.id_venta) AS compras_en_comun
      FROM detalle_ventas dv1
      INNER JOIN ventas v1 ON dv1.id_venta = v1.id_venta AND v1.estado <> 'Cancelado'
      INNER JOIN ventas v2 ON v1.id_cliente = v2.id_cliente AND v2.estado <> 'Cancelado'
      INNER JOIN detalle_ventas dv2 ON v2.id_venta = dv2.id_venta
      INNER JOIN productos p ON dv2.id_producto = p.id_producto
      LEFT JOIN categorias cat ON p.id_categoria = cat.id_categoria
     WHERE dv1.id_producto = p_id_producto AND dv2.id_producto <> p_id_producto
       AND p.eliminado = FALSE AND p.activo = TRUE
     GROUP BY p.id_producto, p.nombre, p.precio, cat.nombre
     ORDER BY compras_en_comun DESC
     LIMIT v_limite;
END //

-- 20. Mueve productos de una categoria a otra y sincroniza total_productos.
DROP PROCEDURE IF EXISTS sp_MoverProductosEntreCategorias //
CREATE PROCEDURE sp_MoverProductosEntreCategorias(IN p_id_origen INT, IN p_id_destino INT)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;

    IF p_id_origen = p_id_destino THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Error: Origen y destino deben ser diferentes.';
    END IF;

    START TRANSACTION;
    UPDATE productos SET id_categoria = p_id_destino WHERE id_producto > 0 AND id_categoria = p_id_origen;
    UPDATE categorias SET total_productos = (SELECT COUNT(*) FROM productos WHERE id_categoria = p_id_origen AND eliminado = FALSE) WHERE id_categoria = p_id_origen;
    UPDATE categorias SET total_productos = (SELECT COUNT(*) FROM productos WHERE id_categoria = p_id_destino AND eliminado = FALSE) WHERE id_categoria = p_id_destino;
    COMMIT;
END //

DELIMITER ;

-- Verificacion rapida de procedimientos y pruebas de lectura
SHOW PROCEDURE STATUS WHERE Db = 'E_commerce';
CALL sp_ObtenerDashboardAdmin();
CALL sp_BuscarProductos(NULL, 2, 50000, 1000000, TRUE);
