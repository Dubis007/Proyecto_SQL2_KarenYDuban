/*Se deben desarrollar 20
 funciones que encapsulen lógica de negocio y cálculos reutilizables.*/
 
 USE E_commerce;

DELIMITER //

-- 1. Calcula el monto total de una venta específica sumando sus detalles.
DROP FUNCTION IF EXISTS fn_CalcularTotalVenta //
CREATE FUNCTION fn_CalcularTotalVenta(p_id_venta INT)
RETURNS DECIMAL(12,2)
READS SQL DATA
BEGIN
    DECLARE v_total DECIMAL(12,2) DEFAULT 0.00;
    SELECT COALESCE(SUM(cantidad * precio_unitario_congelado), 0.00)
      INTO v_total
      FROM detalle_ventas
     WHERE id_venta = p_id_venta;
    RETURN v_total;
END //

-- 2. Valida si hay stock suficiente para un producto activo.
DROP FUNCTION IF EXISTS fn_VerificarDisponibilidadStock //
CREATE FUNCTION fn_VerificarDisponibilidadStock(p_id_producto INT, p_cantidad INT)
RETURNS BOOLEAN
READS SQL DATA
BEGIN
    DECLARE v_stock INT DEFAULT 0;
    DECLARE v_disponible BOOLEAN DEFAULT FALSE;

    SELECT stock
      INTO v_stock
      FROM productos
     WHERE id_producto = p_id_producto
       AND activo = TRUE
       AND eliminado = FALSE;

    IF v_stock IS NOT NULL AND v_stock >= p_cantidad AND p_cantidad > 0 THEN
        SET v_disponible = TRUE;
    END IF;

    RETURN v_disponible;
END //

-- 3. Devuelve el precio actual de un producto.
DROP FUNCTION IF EXISTS fn_ObtenerPrecioProducto //
CREATE FUNCTION fn_ObtenerPrecioProducto(p_id_producto INT)
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
    DECLARE v_precio DECIMAL(10,2) DEFAULT 0.00;
    SELECT COALESCE(precio, 0.00)
      INTO v_precio
      FROM productos
     WHERE id_producto = p_id_producto;
    RETURN v_precio;
END //

-- 4. Calcula la edad de un cliente a partir de su fecha de nacimiento.
DROP FUNCTION IF EXISTS fn_CalcularEdadCliente //
CREATE FUNCTION fn_CalcularEdadCliente(p_id_cliente INT)
RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_fecha_nac DATE;
    SELECT fecha_nacimiento
      INTO v_fecha_nac
      FROM clientes
     WHERE id_cliente = p_id_cliente;

    IF v_fecha_nac IS NULL THEN
        RETURN NULL;
    END IF;

    RETURN TIMESTAMPDIFF(YEAR, v_fecha_nac, CURDATE());
END //

-- 5. Devuelve el nombre y apellido de un cliente en formato estandarizado (Title Case).
DROP FUNCTION IF EXISTS fn_FormatearNombreCompleto //
CREATE FUNCTION fn_FormatearNombreCompleto(p_id_cliente INT)
RETURNS VARCHAR(205)
READS SQL DATA
BEGIN
    DECLARE v_nombre VARCHAR(100);
    DECLARE v_apellido VARCHAR(100);

    SELECT TRIM(nombre), TRIM(apellido)
      INTO v_nombre, v_apellido
      FROM clientes
     WHERE id_cliente = p_id_cliente;

    IF v_nombre IS NULL THEN
        RETURN NULL;
    END IF;

    RETURN CONCAT(
        UPPER(LEFT(v_nombre, 1)), LOWER(SUBSTRING(v_nombre, 2)),
        ' ',
        UPPER(LEFT(v_apellido, 1)), LOWER(SUBSTRING(v_apellido, 2))
    );
END //

-- 6. Devuelve TRUE si un cliente realizó su primera compra en los últimos 30 días.
DROP FUNCTION IF EXISTS fn_EsClienteNuevo //
CREATE FUNCTION fn_EsClienteNuevo(p_id_cliente INT)
RETURNS BOOLEAN
READS SQL DATA
BEGIN
    DECLARE v_primera_compra DATETIME;

    SELECT MIN(fecha_venta)
      INTO v_primera_compra
      FROM ventas
     WHERE id_cliente = p_id_cliente
       AND estado <> 'Cancelado';

    IF v_primera_compra IS NOT NULL AND v_primera_compra >= DATE_SUB(NOW(), INTERVAL 30 DAY) THEN
        RETURN TRUE;
    END IF;

    RETURN FALSE;
END //

-- 7. Calcula el costo de envío basado en el peso total de los productos de una venta.
DROP FUNCTION IF EXISTS fn_CalcularCostoEnvio //
CREATE FUNCTION fn_CalcularCostoEnvio(p_id_venta INT)
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
    DECLARE v_peso_total DECIMAL(10,2) DEFAULT 0.00;

    SELECT COALESCE(SUM(p.peso * dv.cantidad), 0.00)
      INTO v_peso_total
      FROM detalle_ventas dv
      INNER JOIN productos p ON dv.id_producto = p.id_producto
     WHERE dv.id_venta = p_id_venta;

    IF v_peso_total = 0 THEN
        RETURN 0.00;
    ELSEIF v_peso_total <= 2.00 THEN
        RETURN 12000.00;
    ELSEIF v_peso_total <= 10.00 THEN
        RETURN 22000.00;
    ELSE
        RETURN ROUND(22000.00 + ((v_peso_total - 10.00) * 3000.00), 2);
    END IF;
END //

-- 8. Aplica un porcentaje de descuento a un monto dado.
DROP FUNCTION IF EXISTS fn_AplicarDescuento //
CREATE FUNCTION fn_AplicarDescuento(p_monto DECIMAL(12,2), p_porcentaje DECIMAL(5,2))
RETURNS DECIMAL(12,2)
DETERMINISTIC NO SQL
BEGIN
    IF p_porcentaje <= 0 THEN
        RETURN ROUND(p_monto, 2);
    ELSEIF p_porcentaje >= 100 THEN
        RETURN 0.00;
    END IF;

    RETURN ROUND(p_monto * (1 - (p_porcentaje / 100)), 2);
END //

-- 9. Devuelve la fecha de la última compra válida de un cliente.
DROP FUNCTION IF EXISTS fn_ObtenerUltimaFechaCompra //
CREATE FUNCTION fn_ObtenerUltimaFechaCompra(p_id_cliente INT)
RETURNS DATETIME
READS SQL DATA
BEGIN
    DECLARE v_ultima DATETIME;
    SELECT MAX(fecha_venta)
      INTO v_ultima
      FROM ventas
     WHERE id_cliente = p_id_cliente
       AND estado <> 'Cancelado';
    RETURN v_ultima;
END //

-- 10. Comprueba si una cadena tiene un formato de correo electrónico válido.
DROP FUNCTION IF EXISTS fn_ValidarFormatoEmail //
CREATE FUNCTION fn_ValidarFormatoEmail(p_email VARCHAR(150))
RETURNS BOOLEAN
DETERMINISTIC NO SQL
BEGIN
    IF p_email IS NULL THEN
        RETURN FALSE;
    END IF;
    RETURN p_email REGEXP '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$';
END //

-- 11. Devuelve el nombre de la categoría a partir del ID de un producto.
DROP FUNCTION IF EXISTS fn_ObtenerNombreCategoria //
CREATE FUNCTION fn_ObtenerNombreCategoria(p_id_producto INT)
RETURNS VARCHAR(100)
READS SQL DATA
BEGIN
    DECLARE v_categoria VARCHAR(100);
    SELECT cat.nombre
      INTO v_categoria
      FROM productos p
      INNER JOIN categorias cat ON p.id_categoria = cat.id_categoria
     WHERE p.id_producto = p_id_producto;
    RETURN v_categoria;
END //

-- 12. Cuenta el número total de compras válidas realizadas por un cliente.
DROP FUNCTION IF EXISTS fn_ContarVentasCliente //
CREATE FUNCTION fn_ContarVentasCliente(p_id_cliente INT)
RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_total INT DEFAULT 0;
    SELECT COUNT(*)
      INTO v_total
      FROM ventas
     WHERE id_cliente = p_id_cliente
       AND estado <> 'Cancelado';
    RETURN v_total;
END //

-- 13. Devuelve el número de días transcurridos desde la última compra de un cliente.
DROP FUNCTION IF EXISTS fn_CalcularDiasDesdeUltimaCompra //
CREATE FUNCTION fn_CalcularDiasDesdeUltimaCompra(p_id_cliente INT)
RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_ultima DATETIME;
    SELECT MAX(fecha_venta)
      INTO v_ultima
      FROM ventas
     WHERE id_cliente = p_id_cliente
       AND estado <> 'Cancelado';

    IF v_ultima IS NULL THEN
        RETURN NULL;
    END IF;

    RETURN DATEDIFF(CURDATE(), DATE(v_ultima));
END //

-- 14. Asigna un estado de lealtad (Bronce, Plata, Oro) según el gasto total histórico.
DROP FUNCTION IF EXISTS fn_DeterminarEstadoLealtad //
CREATE FUNCTION fn_DeterminarEstadoLealtad(p_id_cliente INT)
RETURNS VARCHAR(20)
READS SQL DATA
BEGIN
    DECLARE v_gasto DECIMAL(12,2) DEFAULT 0.00;

    SELECT COALESCE(SUM(total), 0.00)
      INTO v_gasto
      FROM ventas
     WHERE id_cliente = p_id_cliente
       AND estado <> 'Cancelado';

    IF v_gasto >= 3000000.00 THEN
        RETURN 'Oro';
    ELSEIF v_gasto >= 1000000.00 THEN
        RETURN 'Plata';
    ELSE
        RETURN 'Bronce';
    END IF;
END //

-- 15. Genera un código SKU único basado en la categoría y el nombre del producto.
DROP FUNCTION IF EXISTS fn_GenerarSKU //
CREATE FUNCTION fn_GenerarSKU(p_nombre_producto VARCHAR(150), p_id_categoria INT)
RETURNS VARCHAR(50)
READS SQL DATA
BEGIN
    DECLARE v_pref_cat VARCHAR(10) DEFAULT 'GEN';
    DECLARE v_pref_prod VARCHAR(10);
    DECLARE v_consecutivo INT DEFAULT 0;

    SELECT UPPER(LEFT(TRIM(nombre), 4))
      INTO v_pref_cat
      FROM categorias
     WHERE id_categoria = p_id_categoria;

    SET v_pref_prod = UPPER(LEFT(REPLACE(TRIM(p_nombre_producto), ' ', ''), 3));

    SELECT COUNT(*) + 1
      INTO v_consecutivo
      FROM productos;

    RETURN CONCAT(v_pref_cat, '-', v_pref_prod, '-', LPAD(v_consecutivo, 3, '0'));
END //

-- 16. Calcula el impuesto (IVA 19%) sobre el total de una venta.
DROP FUNCTION IF EXISTS fn_CalcularIVA //
CREATE FUNCTION fn_CalcularIVA(p_id_venta INT)
RETURNS DECIMAL(12,2)
READS SQL DATA
BEGIN
    DECLARE v_subtotal DECIMAL(12,2) DEFAULT 0.00;

    SELECT COALESCE(SUM(cantidad * precio_unitario_congelado), 0.00)
      INTO v_subtotal
      FROM detalle_ventas
     WHERE id_venta = p_id_venta;

    RETURN ROUND(v_subtotal * 0.19, 2);
END //

-- 17. Suma el stock disponible de todos los productos activos de una categoría.
DROP FUNCTION IF EXISTS fn_ObtenerStockTotalPorCategoria //
CREATE FUNCTION fn_ObtenerStockTotalPorCategoria(p_id_categoria INT)
RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_stock_total INT DEFAULT 0;

    SELECT COALESCE(SUM(stock), 0)
      INTO v_stock_total
      FROM productos
     WHERE id_categoria = p_id_categoria
       AND eliminado = FALSE;

    RETURN v_stock_total;
END //

-- 18. Calcula la fecha estimada de entrega de un pedido según la ciudad del cliente.
DROP FUNCTION IF EXISTS fn_EstimarFechaEntrega //
CREATE FUNCTION fn_EstimarFechaEntrega(p_id_venta INT)
RETURNS DATE
READS SQL DATA
BEGIN
    DECLARE v_fecha DATETIME;
    DECLARE v_ciudad VARCHAR(100);
    DECLARE v_dias_envio INT DEFAULT 5;

    SELECT v.fecha_venta, c.ciudad
      INTO v_fecha, v_ciudad
      FROM ventas v
      INNER JOIN clientes c ON v.id_cliente = c.id_cliente
     WHERE v.id_venta = p_id_venta;

    IF v_fecha IS NULL THEN
        RETURN NULL;
    END IF;

    -- Ciudades con sucursal física tienen entrega más rápida (2 días); otras ciudades (5 días)
    IF v_ciudad IN ('Bogotá', 'Medellín', 'Bucaramanga') THEN
        SET v_dias_envio = 2;
    END IF;

    RETURN DATE_ADD(DATE(v_fecha), INTERVAL v_dias_envio DAY);
END //

-- 19. Convierte un monto a otra moneda usando una tasa de cambio dada.
DROP FUNCTION IF EXISTS fn_ConvertirMoneda //
CREATE FUNCTION fn_ConvertirMoneda(p_monto DECIMAL(14,2), p_tasa_cambio DECIMAL(12,6))
RETURNS DECIMAL(14,2)
DETERMINISTIC NO SQL
BEGIN
    IF p_monto IS NULL OR p_tasa_cambio IS NULL OR p_tasa_cambio <= 0 THEN
        RETURN 0.00;
    END IF;
    RETURN ROUND(p_monto * p_tasa_cambio, 2);
END //

-- 20. Verifica si una contraseña cumple con criterios de seguridad (mín. 8 caracteres, mayús, minús, número y símbolo).
DROP FUNCTION IF EXISTS fn_ValidarComplejidadContrasena //
CREATE FUNCTION fn_ValidarComplejidadContrasena(p_contrasena VARCHAR(255))
RETURNS BOOLEAN
DETERMINISTIC NO SQL
BEGIN
    IF p_contrasena IS NULL OR CHAR_LENGTH(p_contrasena) < 8 THEN
        RETURN FALSE;
    END IF;

    IF REGEXP_LIKE(p_contrasena, '[A-Z]', 'c')
       AND REGEXP_LIKE(p_contrasena, '[a-z]', 'c')
       AND REGEXP_LIKE(p_contrasena, '[0-9]', 'c')
       AND REGEXP_LIKE(p_contrasena, '[^A-Za-z0-9]', 'c') THEN
        RETURN TRUE;
    END IF;

    RETURN FALSE;
END //

DELIMITER ;
-- Pruebas para este bloque

SELECT fn_CalcularTotalVenta(1), fn_CalcularCostoEnvio(1), fn_CalcularEdadCliente(1), fn_ValidarFormatoEmail('prueba@correo.com');

SELECT 
    fn_ObtenerNombreCategoria(1) AS categoria,
    fn_ContarVentasCliente(1) AS compras,
    fn_DeterminarEstadoLealtad(1) AS lealtad,
    fn_GenerarSKU('Mouse Gamer Pro', 2) AS sku_nuevo,
    fn_CalcularIVA(1) AS iva,
    fn_EstimarFechaEntrega(1) AS entrega_estimada,
    fn_ValidarComplejidadContrasena('ClaveSegura2026!') AS password_valida;