/*Se deben crear consultas SQL para responder a las siguientes 20 
preguntas de negocio, demostrando capacidad analítica sobre los datos.*/


USE E_commerce;

-- 1. Top 10 Productos Más Vendidos: Generar un ranking con los 10 productos que han generado más ingresos.
SELECT 
    p.id_producto,
    p.nombre,
    SUM(dv.cantidad) AS unidades_vendidas,
    SUM(dv.cantidad * dv.precio_unitario_congelado) AS ingresos_totales
FROM productos p
INNER JOIN detalle_ventas dv ON p.id_producto = dv.id_producto
INNER JOIN ventas v ON dv.id_venta = v.id_venta
WHERE v.estado <> 'Cancelado'
GROUP BY p.id_producto, p.nombre
ORDER BY ingresos_totales DESC
LIMIT 10;

-- 2. Productos con Bajas Ventas: Identificar los productos en el 10% inferior de ventas para considerar su descontinuación.
WITH ventas_por_producto AS (
    SELECT 
        p.id_producto,
        p.nombre,
        COALESCE(SUM(CASE WHEN v.estado <> 'Cancelado' THEN dv.cantidad ELSE 0 END), 0) AS unidades_vendidas,
        NTILE(10) OVER (ORDER BY COALESCE(SUM(CASE WHEN v.estado <> 'Cancelado' THEN dv.cantidad ELSE 0 END), 0) ASC) AS decil
    FROM productos p
    LEFT JOIN detalle_ventas dv ON p.id_producto = dv.id_producto
    LEFT JOIN ventas v ON dv.id_venta = v.id_venta
    WHERE p.eliminado = FALSE
    GROUP BY p.id_producto, p.nombre
)
SELECT id_producto, nombre, unidades_vendidas
FROM ventas_por_producto
WHERE decil = 1
ORDER BY unidades_vendidas ASC;

-- 3. Clientes VIP: Listar los 5 clientes con el mayor valor de vida (LTV), basado en su gasto total histórico.
SELECT 
    c.id_cliente,
    CONCAT(c.nombre, ' ', c.apellido) AS cliente,
    c.email,
    COUNT(v.id_venta) AS total_pedidos,
    COALESCE(SUM(v.total), 0) AS ltv_historico
FROM clientes c
INNER JOIN ventas v ON c.id_cliente = v.id_cliente
WHERE v.estado <> 'Cancelado'
GROUP BY c.id_cliente, c.nombre, c.apellido, c.email
ORDER BY ltv_historico DESC
LIMIT 5;

-- 4. Análisis de Ventas Mensuales: Mostrar las ventas totales agrupadas por mes y año.
SELECT 
    YEAR(fecha_venta) AS anio,
    MONTH(fecha_venta) AS mes,
    COUNT(id_venta) AS cantidad_ventas,
    SUM(total) AS total_ingresos
FROM ventas
WHERE estado <> 'Cancelado'
GROUP BY YEAR(fecha_venta), MONTH(fecha_venta)
ORDER BY anio ASC, mes ASC;

-- 5. Crecimiento de Clientes: Calcular el número de nuevos clientes registrados por trimestre.
SELECT 
    YEAR(fecha_registro) AS anio,
    QUARTER(fecha_registro) AS trimestre,
    COUNT(id_cliente) AS nuevos_clientes
FROM clientes
GROUP BY YEAR(fecha_registro), QUARTER(fecha_registro)
ORDER BY anio ASC, trimestre ASC;

-- 6. Tasa de Compra Repetida: Determinar qué porcentaje de clientes ha realizado más de una compra.
WITH compras_cliente AS (
    SELECT 
        c.id_cliente,
        COUNT(v.id_venta) AS num_compras
    FROM clientes c
    LEFT JOIN ventas v ON c.id_cliente = v.id_cliente AND v.estado <> 'Cancelado'
    GROUP BY c.id_cliente
)
SELECT 
    COUNT(*) AS total_clientes,
    SUM(CASE WHEN num_compras > 1 THEN 1 ELSE 0 END) AS clientes_recurrentes,
    ROUND(
        (SUM(CASE WHEN num_compras > 1 THEN 1 ELSE 0 END) / COUNT(*)) * 100,
        2
    ) AS porcentaje_compra_repetida
FROM compras_cliente;

-- 7. Productos Comprados Juntos Frecuentemente: Identificar pares de productos que a menudo se compran en la misma transacción.
SELECT 
    p1.id_producto AS id_producto_1,
    p1.nombre AS producto_1,
    p2.id_producto AS id_producto_2,
    p2.nombre AS producto_2,
    COUNT(*) AS veces_comprados_juntos
FROM detalle_ventas dv1
INNER JOIN detalle_ventas dv2 
    ON dv1.id_venta = dv2.id_venta 
    AND dv1.id_producto < dv2.id_producto
INNER JOIN ventas v ON dv1.id_venta = v.id_venta
INNER JOIN productos p1 ON dv1.id_producto = p1.id_producto
INNER JOIN productos p2 ON dv2.id_producto = p2.id_producto
WHERE v.estado <> 'Cancelado'
GROUP BY p1.id_producto, p1.nombre, p2.id_producto, p2.nombre
ORDER BY veces_comprados_juntos DESC, producto_1 ASC;

-- 8. Rotación de Inventario: Calcular la tasa de rotación de stock para cada categoría de producto.
WITH stock_categoria AS (
    SELECT 
        id_categoria,
        SUM(stock) AS stock_actual_total
    FROM productos
    WHERE eliminado = FALSE
    GROUP BY id_categoria
),
ventas_categoria AS (
    SELECT 
        p.id_categoria,
        COALESCE(SUM(dv.cantidad), 0) AS unidades_vendidas
    FROM productos p
    LEFT JOIN detalle_ventas dv ON p.id_producto = dv.id_producto
    LEFT JOIN ventas v ON dv.id_venta = v.id_venta AND v.estado <> 'Cancelado'
    WHERE p.eliminado = FALSE
    GROUP BY p.id_categoria
)
SELECT 
    cat.id_categoria,
    cat.nombre AS categoria,
    vc.unidades_vendidas,
    sc.stock_actual_total,
    ROUND(vc.unidades_vendidas / NULLIF(sc.stock_actual_total, 0), 2) AS tasa_rotacion
FROM categorias cat
INNER JOIN stock_categoria sc ON cat.id_categoria = sc.id_categoria
INNER JOIN ventas_categoria vc ON cat.id_categoria = vc.id_categoria
ORDER BY tasa_rotacion DESC;

-- 9. Productos que Necesitan Reabastecimiento: Listar productos cuyo stock actual está por debajo de su umbral mínimo.
SELECT 
    p.id_producto,
    p.sku,
    p.nombre,
    p.stock,
    p.stock_minimo,
    (p.stock_minimo - p.stock) AS unidades_faltantes,
    pr.nombre AS proveedor,
    pr.email_contacto
FROM productos p
INNER JOIN proveedores pr ON p.id_proveedor = pr.id_proveedor
WHERE p.stock < p.stock_minimo
  AND p.eliminado = FALSE
ORDER BY unidades_faltantes DESC;

-- 10. Análisis de Carrito Abandonado (Simulado): Identificar clientes que agregaron productos pero no completaron una venta en un período determinado.
SELECT 
    c.id_cliente,
    CONCAT(c.nombre, ' ', c.apellido) AS cliente,
    c.email,
    ca.id_carrito,
    ca.fecha_actualizacion AS ultima_actividad_carrito,
    SUM(cd.cantidad) AS total_articulos_en_carrito,
    SUM(cd.cantidad * p.precio) AS valor_estimado_carrito
FROM carrito ca
INNER JOIN clientes c ON ca.id_cliente = c.id_cliente
INNER JOIN carrito_detalle cd ON ca.id_carrito = cd.id_carrito
INNER JOIN productos p ON cd.id_producto = p.id_producto
WHERE NOT EXISTS (
    SELECT 1 
    FROM ventas v
    WHERE v.id_cliente = ca.id_cliente
      AND v.fecha_venta >= ca.fecha_actualizacion
      AND v.estado <> 'Cancelado'
)
GROUP BY c.id_cliente, c.nombre, c.apellido, c.email, ca.id_carrito, ca.fecha_actualizacion
ORDER BY ca.fecha_actualizacion ASC;

-- 11. Rendimiento de Proveedores: Clasificar a los proveedores según el volumen de ventas de sus productos.
SELECT 
    pr.id_proveedor,
    pr.nombre AS proveedor,
    COALESCE(SUM(dv.cantidad), 0) AS unidades_vendidas,
    COALESCE(SUM(dv.cantidad * dv.precio_unitario_congelado), 0) AS ingresos_generados,
    RANK() OVER (ORDER BY COALESCE(SUM(dv.cantidad * dv.precio_unitario_congelado), 0) DESC) AS ranking
FROM proveedores pr
LEFT JOIN productos p ON pr.id_proveedor = p.id_proveedor
LEFT JOIN detalle_ventas dv ON p.id_producto = dv.id_producto
LEFT JOIN ventas v ON dv.id_venta = v.id_venta AND v.estado <> 'Cancelado'
GROUP BY pr.id_proveedor, pr.nombre
ORDER BY ranking ASC;

-- 12. Análisis Geográfico de Ventas: Agrupar las ventas por ciudad o región del cliente.
SELECT 
    c.region,
    c.ciudad,
    COUNT(v.id_venta) AS total_pedidos,
    SUM(v.total) AS ingresos_totales
FROM ventas v
INNER JOIN clientes c ON v.id_cliente = c.id_cliente
WHERE v.estado <> 'Cancelado'
GROUP BY c.region, c.ciudad
ORDER BY ingresos_totales DESC;

-- 13. Ventas por Hora del Día: Determinar las horas pico de compras para optimizar campañas de marketing.
SELECT 
    HOUR(fecha_venta) AS hora_dia,
    COUNT(id_venta) AS cantidad_pedidos,
    SUM(total) AS ingresos_totales
FROM ventas
WHERE estado <> 'Cancelado'
GROUP BY HOUR(fecha_venta)
ORDER BY cantidad_pedidos DESC, ingresos_totales DESC;

-- 14. Impacto de Promociones: Comparar las ventas de un producto antes, durante y después de una campaña de descuento.
WITH ventas_periodo AS (
    SELECT 
        p.id_producto,
        p.nombre,
        CASE 
            WHEN v.fecha_venta < pr.fecha_inicio THEN '1. Antes'
            WHEN v.fecha_venta BETWEEN pr.fecha_inicio AND pr.fecha_fin THEN '2. Durante'
            ELSE '3. Después'
        END AS periodo,
        dv.cantidad,
        (dv.cantidad * dv.precio_unitario_congelado) AS subtotal
    FROM detalle_ventas dv
    INNER JOIN ventas v ON dv.id_venta = v.id_venta
    INNER JOIN productos p ON dv.id_producto = p.id_producto
    CROSS JOIN promociones pr
    WHERE pr.codigo = 'OCTUBRE10'
      AND v.estado <> 'Cancelado'
)
SELECT 
    id_producto,
    nombre AS producto,
    periodo,
    SUM(cantidad) AS unidades_vendidas,
    SUM(subtotal) AS ingresos
FROM ventas_periodo
GROUP BY id_producto, nombre, periodo
ORDER BY nombre ASC, periodo ASC;

-- 15. Análisis de Cohort: Analizar la retención de clientes mes a mes desde su primera compra.
WITH primera_compra AS (
    SELECT 
        id_cliente,
        DATE_FORMAT(MIN(fecha_venta), '%Y-%m-01') AS cohorte_mes
    FROM ventas
    WHERE estado <> 'Cancelado'
    GROUP BY id_cliente
),
actividad_mensual AS (
    SELECT DISTINCT
        id_cliente,
        DATE_FORMAT(fecha_venta, '%Y-%m-01') AS mes_compra
    FROM ventas
    WHERE estado <> 'Cancelado'
)
SELECT 
    pc.cohorte_mes,
    TIMESTAMPDIFF(MONTH, pc.cohorte_mes, am.mes_compra) AS mes_desde_primera_compra,
    COUNT(DISTINCT am.id_cliente) AS clientes_activos
FROM primera_compra pc
INNER JOIN actividad_mensual am ON pc.id_cliente = am.id_cliente
GROUP BY pc.cohorte_mes, mes_desde_primera_compra
ORDER BY pc.cohorte_mes ASC, mes_desde_primera_compra ASC;

-- 16. Margen de Beneficio por Producto: Calcular el margen de beneficio para cada producto.
SELECT 
    p.id_producto,
    p.nombre,
    p.precio,
    p.costo,
    (p.precio - p.costo) AS margen_unitario,
    ROUND(((p.precio - p.costo) / p.precio) * 100, 2) AS porcentaje_margen,
    COALESCE(SUM(CASE WHEN v.estado <> 'Cancelado' THEN dv.cantidad * (dv.precio_unitario_congelado - p.costo) ELSE 0 END), 0) AS utilidad_historica_total
FROM productos p
LEFT JOIN detalle_ventas dv ON p.id_producto = dv.id_producto
LEFT JOIN ventas v ON dv.id_venta = v.id_venta
WHERE p.eliminado = FALSE
GROUP BY p.id_producto, p.nombre, p.precio, p.costo
ORDER BY porcentaje_margen DESC;

-- 17. Tiempo Promedio Entre Compras: Calcular el tiempo medio que tarda un cliente en volver a comprar.
WITH compras_con_anterior AS (
    SELECT 
        id_cliente,
        fecha_venta,
        LAG(fecha_venta) OVER (PARTITION BY id_cliente ORDER BY fecha_venta) AS compra_anterior
    FROM ventas
    WHERE estado <> 'Cancelado'
)
SELECT 
    ROUND(AVG(DATEDIFF(fecha_venta, compra_anterior)), 1) AS promedio_dias_entre_compras
FROM compras_con_anterior
WHERE compra_anterior IS NOT NULL;

-- 18. Productos Más Vistos vs. Comprados: Comparar los productos más visitados con los más comprados.
WITH compras_producto AS (
    SELECT 
        dv.id_producto,
        COALESCE(SUM(dv.cantidad), 0) AS unidades_compradas
    FROM detalle_ventas dv
    INNER JOIN ventas v ON dv.id_venta = v.id_venta
    WHERE v.estado <> 'Cancelado'
    GROUP BY dv.id_producto
)
SELECT 
    p.id_producto,
    p.nombre,
    p.vistas AS total_vistas,
    COALESCE(cp.unidades_compradas, 0) AS unidades_compradas,
    ROUND((COALESCE(cp.unidades_compradas, 0) / NULLIF(p.vistas, 0)) * 100, 2) AS tasa_conversion_pct
FROM productos p
LEFT JOIN compras_producto cp ON p.id_producto = cp.id_producto
WHERE p.eliminado = FALSE
ORDER BY p.vistas DESC, unidades_compradas DESC;

-- 19. Segmentación de Clientes (RFM): Clasificar a los clientes en segmentos (Recencia, Frecuencia, Monetario).
WITH metricas_rfm AS (
    SELECT 
        c.id_cliente,
        CONCAT(c.nombre, ' ', c.apellido) AS cliente,
        DATEDIFF(CURDATE(), MAX(v.fecha_venta)) AS recencia_dias,
        COUNT(v.id_venta) AS frecuencia,
        SUM(v.total) AS monetario
    FROM clientes c
    INNER JOIN ventas v ON c.id_cliente = v.id_cliente
    WHERE v.estado <> 'Cancelado'
    GROUP BY c.id_cliente, c.nombre, c.apellido
),
puntajes_rfm AS (
    SELECT 
        *,
        NTILE(3) OVER (ORDER BY recencia_dias DESC) AS r_score, -- 3 = compra más reciente
        NTILE(3) OVER (ORDER BY frecuencia ASC) AS f_score,      -- 3 = mayor frecuencia
        NTILE(3) OVER (ORDER BY monetario ASC) AS m_score        -- 3 = mayor gasto
    FROM metricas_rfm
)
SELECT 
    id_cliente,
    cliente,
    recencia_dias,
    frecuencia,
    monetario,
    CONCAT(r_score, f_score, m_score) AS codigo_rfm,
    CASE 
        WHEN r_score = 3 AND f_score >= 2 AND m_score >= 2 THEN 'VIP / Campeón'
        WHEN f_score >= 2 AND m_score >= 2 THEN 'Cliente Leal'
        WHEN r_score = 1 THEN 'En Riesgo / Inactivo'
        ELSE 'Ocasional / En Desarrollo'
    END AS segmento
FROM puntajes_rfm
ORDER BY monetario DESC;

-- 20. Predicción de Demanda Simple: Proyectar las ventas del próximo mes para una categoría específica (Electrónica).
WITH ventas_mensuales_categoria AS (
    SELECT 
        YEAR(v.fecha_venta) AS anio,
        MONTH(v.fecha_venta) AS mes,
        SUM(dv.cantidad) AS unidades_mes,
        SUM(dv.cantidad * dv.precio_unitario_congelado) AS ingresos_mes
    FROM ventas v
    INNER JOIN detalle_ventas dv ON v.id_venta = dv.id_venta
    INNER JOIN productos p ON dv.id_producto = p.id_producto
    INNER JOIN categorias cat ON p.id_categoria = cat.id_categoria
    WHERE cat.nombre = 'Electrónica'
      AND v.estado <> 'Cancelado'
    GROUP BY YEAR(v.fecha_venta), MONTH(v.fecha_venta)
)
SELECT 
    'Electrónica' AS categoria,
    COUNT(*) AS meses_analizados,
    ROUND(AVG(unidades_mes), 0) AS proyeccion_unidades_proximo_mes,
    ROUND(AVG(ingresos_mes), 2) AS proyeccion_ingresos_proximo_mes
FROM ventas_mensuales_categoria;