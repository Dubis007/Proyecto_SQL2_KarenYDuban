--  Codigo sql de esquemas y datos. 
DROP DATABASE IF EXISTS E_commerce;
CREATE DATABASE E_commerce;

USE E_commerce;

CREATE TABLE categorias (
    id_categoria INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL UNIQUE,
    descripcion TEXT,
    total_productos INT NOT NULL DEFAULT 0 
);

CREATE TABLE IF NOT EXISTS proveedores (
    id_proveedor INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(150) NOT NULL,
    email_contacto VARCHAR(150) UNIQUE,
    telefono_contacto VARCHAR(30)
);

CREATE TABLE IF NOT EXISTS sucursales (
    id_sucursal INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL,
    ciudad VARCHAR(100) NOT NULL,
    region VARCHAR(100) NOT NULL
);

CREATE TABLE IF NOT EXISTS promociones (
    id_promocion INT AUTO_INCREMENT PRIMARY KEY,
    codigo VARCHAR(50) NOT NULL UNIQUE,
    descuento_porcentaje DECIMAL(5,2) NOT NULL CHECK (descuento_porcentaje > 0 AND descuento_porcentaje <= 100),
    fecha_inicio DATETIME NOT NULL,
    fecha_fin DATETIME NOT NULL,
    activo BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS productos (
    id_producto INT AUTO_INCREMENT PRIMARY KEY,
    id_categoria INT NULL,
    id_proveedor INT NOT NULL,
    nombre VARCHAR(150) NOT NULL UNIQUE,
    descripcion TEXT,
    precio DECIMAL(10,2) NOT NULL CHECK (precio > 0),
    costo DECIMAL(10,2) NOT NULL CHECK (costo >= 0),
    stock INT NOT NULL DEFAULT 0 CHECK (stock >= 0),
    stock_minimo INT NOT NULL DEFAULT 5 CHECK (stock_minimo >= 0),
    sku VARCHAR(50) NOT NULL UNIQUE,
    peso DECIMAL(8,2) NOT NULL DEFAULT 0.50,
    ubicacion VARCHAR(50),
    vistas INT NOT NULL DEFAULT 0,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    eliminado BOOLEAN NOT NULL DEFAULT FALSE,
    fecha_creacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_modificacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_eliminacion DATETIME NULL,
    FOREIGN KEY (id_categoria) REFERENCES categorias(id_categoria) ON DELETE RESTRICT ON UPDATE CASCADE,
    FOREIGN KEY (id_proveedor) REFERENCES proveedores(id_proveedor) ON DELETE RESTRICT ON UPDATE CASCADE
);

CREATE TABLE  IF NOT EXISTS clientes (
    id_cliente INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL,
    apellido VARCHAR(100) NOT NULL,
    email VARCHAR(150) NOT NULL UNIQUE,
    contrasena VARCHAR(255) NOT NULL,
    direccion_envio TEXT,
    ciudad VARCHAR(100),
    region VARCHAR(100),
    fecha_nacimiento DATE NULL,
    total_gastado DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    nivel_lealtad ENUM('Bronce', 'Plata', 'Oro') NOT NULL DEFAULT 'Bronce',
    fecha_ultimo_pedido DATETIME NULL,
    id_referido_por INT NULL,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    fecha_registro DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (id_referido_por) REFERENCES clientes(id_cliente) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS ventas (
    id_venta INT AUTO_INCREMENT PRIMARY KEY,
    id_cliente INT NOT NULL,
    id_sucursal INT NOT NULL,
    id_promocion INT NULL,
    fecha_venta DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    estado ENUM('Pendiente de Pago', 'Pagado', 'Procesando', 'Enviado', 'Entregado', 'Cancelado') NOT NULL DEFAULT 'Pendiente de Pago',
    total DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    FOREIGN KEY (id_cliente) REFERENCES clientes(id_cliente) ON DELETE RESTRICT,
    FOREIGN KEY (id_sucursal) REFERENCES sucursales(id_sucursal) ON DELETE RESTRICT,
    FOREIGN KEY (id_promocion) REFERENCES promociones(id_promocion) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS detalle_ventas (
    id_detalle INT AUTO_INCREMENT PRIMARY KEY,
    id_venta INT NOT NULL,
    id_producto INT NOT NULL,
    cantidad INT NOT NULL CHECK (cantidad > 0),
    precio_unitario_congelado DECIMAL(10,2) NOT NULL CHECK (precio_unitario_congelado > 0),
    FOREIGN KEY (id_venta) REFERENCES ventas(id_venta) ON DELETE CASCADE,
    FOREIGN KEY (id_producto) REFERENCES productos(id_producto) ON DELETE RESTRICT
);

CREATE TABLE IF NOT EXISTS carrito (
    id_carrito INT AUTO_INCREMENT PRIMARY KEY,
    id_cliente INT NOT NULL,
    fecha_creacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_actualizacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (id_cliente) REFERENCES clientes(id_cliente) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS carrito_detalle (
    id_carrito_detalle INT AUTO_INCREMENT PRIMARY KEY,
    id_carrito INT NOT NULL,
    id_producto INT NOT NULL,
    cantidad INT NOT NULL CHECK (cantidad > 0),
    FOREIGN KEY (id_carrito) REFERENCES carrito(id_carrito) ON DELETE CASCADE,
    FOREIGN KEY (id_producto) REFERENCES productos(id_producto) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS vistas_productos (
    id_vista INT AUTO_INCREMENT PRIMARY KEY,
    id_producto INT NOT NULL,
    id_cliente INT NULL,
    fecha_vista DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (id_producto) REFERENCES productos(id_producto) ON DELETE CASCADE,
    FOREIGN KEY (id_cliente) REFERENCES clientes(id_cliente) ON DELETE SET NULL
);

-- Reseñas 
CREATE TABLE IF NOT EXISTS resenas (
    id_resena INT AUTO_INCREMENT PRIMARY KEY,
    id_producto INT NOT NULL,
    id_cliente INT NOT NULL,
    calificacion TINYINT NOT NULL CHECK (calificacion BETWEEN 1 AND 5),
    comentario TEXT,
    fecha_resena DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (id_producto) REFERENCES productos(id_producto) ON DELETE CASCADE,
    FOREIGN KEY (id_cliente) REFERENCES clientes(id_cliente) ON DELETE CASCADE
);


CREATE TABLE IF NOT EXISTS pagos (
    id_pago INT AUTO_INCREMENT PRIMARY KEY,
    id_venta INT NOT NULL,
    monto DECIMAL(12,2) NOT NULL CHECK (monto > 0),
    metodo_pago ENUM('Tarjeta', 'Transferencia', 'PSE', 'Efectivo') NOT NULL,
    estado ENUM('Aprobado', 'Rechazado', 'Pendiente') NOT NULL DEFAULT 'Aprobado',
    fecha_pago DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (id_venta) REFERENCES ventas(id_venta) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS devoluciones (
    id_devolucion INT AUTO_INCREMENT PRIMARY KEY,
    id_venta INT NOT NULL,
    id_producto INT NOT NULL,
    cantidad INT NOT NULL CHECK (cantidad > 0),
    motivo VARCHAR(255) NOT NULL,
    credito_generado DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    fecha_devolucion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (id_venta) REFERENCES ventas(id_venta) ON DELETE RESTRICT,
    FOREIGN KEY (id_producto) REFERENCES productos(id_producto) ON DELETE RESTRICT
);

CREATE TABLE IF NOT EXISTS movimientos_stock (
    id_movimiento INT AUTO_INCREMENT PRIMARY KEY,
    id_producto INT NOT NULL,
    cantidad_cambio INT NOT NULL,
    tipo_movimiento ENUM('Entrada', 'Salida', 'Ajuste', 'Devolucion') NOT NULL,
    motivo VARCHAR(255) NOT NULL,
    fecha_movimiento DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (id_producto) REFERENCES productos(id_producto) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS direcciones_envio (
    id_direccion INT AUTO_INCREMENT PRIMARY KEY,
    id_cliente INT NOT NULL,
    direccion TEXT NOT NULL,
    ciudad VARCHAR(100) NOT NULL,
    region VARCHAR(100) NOT NULL,
    es_principal BOOLEAN NOT NULL DEFAULT TRUE,
    FOREIGN KEY (id_cliente) REFERENCES clientes(id_cliente) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS log_cambios_precio (
    id_log INT AUTO_INCREMENT PRIMARY KEY,
    id_producto INT NOT NULL,
    precio_anterior DECIMAL(10,2) NOT NULL,
    precio_nuevo DECIMAL(10,2) NOT NULL,
    usuario VARCHAR(100) NOT NULL,
    fecha_cambio DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE log_clientes (
    id_log INT AUTO_INCREMENT PRIMARY KEY,
    id_cliente INT NOT NULL,
    accion VARCHAR(50) NOT NULL,
    detalle VARCHAR(255),
    fecha_log DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE log_estado_pedidos (
    id_log INT AUTO_INCREMENT PRIMARY KEY,
    id_venta INT NOT NULL,
    estado_anterior VARCHAR(50),
    estado_nuevo VARCHAR(50) NOT NULL,
    usuario VARCHAR(100) NOT NULL,
    fecha_cambio DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE alertas_stock (
    id_alerta INT AUTO_INCREMENT PRIMARY KEY,
    id_producto INT NOT NULL,
    stock_actual INT NOT NULL,
    stock_minimo INT NOT NULL,
    mensaje VARCHAR(255) NOT NULL,
    atendida BOOLEAN NOT NULL DEFAULT FALSE,
    fecha_alerta DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE ventas_archivo (
    id_archivo INT AUTO_INCREMENT PRIMARY KEY,
    id_venta_original INT NOT NULL,
    id_cliente INT NOT NULL,
    id_sucursal INT NOT NULL,
    fecha_venta DATETIME NOT NULL,
    estado VARCHAR(50) NOT NULL,
    total DECIMAL(12,2) NOT NULL,
    fecha_archivo DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE permisos_sistema (
    id_permiso INT AUTO_INCREMENT PRIMARY KEY,
    usuario_bd VARCHAR(100) NOT NULL,
    rol_asignado VARCHAR(100) NOT NULL,
    objeto VARCHAR(100) NOT NULL,
    tipo_permiso VARCHAR(50) NOT NULL,
    fecha_asignacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE log_permisos (
    id_log INT AUTO_INCREMENT PRIMARY KEY,
    usuario_bd VARCHAR(100) NOT NULL,
    accion VARCHAR(50) NOT NULL,
    detalle VARCHAR(255),
    usuario_responsable VARCHAR(100) NOT NULL,
    fecha_cambio DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE log_intentos_login (
    id_intento INT AUTO_INCREMENT PRIMARY KEY,
    usuario_intento VARCHAR(100) NOT NULL,
    host_origen VARCHAR(100),
    exito BOOLEAN NOT NULL,
    mensaje VARCHAR(255),
    fecha_intento DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE logs_historicos (
    id_historico INT AUTO_INCREMENT PRIMARY KEY,
    tabla_origen VARCHAR(100) NOT NULL,
    registro_json JSON NOT NULL,
    fecha_original DATETIME NOT NULL,
    fecha_archivado DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE usuario_sucursal (
    usuario_bd VARCHAR(100) PRIMARY KEY,
    id_sucursal INT NOT NULL,
    FOREIGN KEY (id_sucursal) REFERENCES sucursales(id_sucursal) ON DELETE CASCADE
);

CREATE TABLE resumen_ventas_diarias (
    fecha DATE PRIMARY KEY,
    total_ventas DECIMAL(14,2) NOT NULL DEFAULT 0.00,
    cantidad_pedidos INT NOT NULL DEFAULT 0,
    ticket_promedio DECIMAL(12,2) NOT NULL DEFAULT 0.00
);

CREATE TABLE lista_reabastecimiento (
    id_registro INT AUTO_INCREMENT PRIMARY KEY,
    id_producto INT NOT NULL,
    stock_actual INT NOT NULL,
    stock_minimo INT NOT NULL,
    cantidad_sugerida INT NOT NULL,
    fecha_generacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE ranking_productos (
    id_producto INT PRIMARY KEY,
    unidades_vendidas INT NOT NULL DEFAULT 0,
    ingresos_totales DECIMAL(14,2) NOT NULL DEFAULT 0.00,
    posicion INT NOT NULL,
    fecha_actualizacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE kpis_mensuales (
    id_kpi INT AUTO_INCREMENT PRIMARY KEY,
    anio SMALLINT NOT NULL,
    mes TINYINT NOT NULL,
    ingresos_totales DECIMAL(14,2) NOT NULL DEFAULT 0.00,
    total_pedidos INT NOT NULL DEFAULT 0,
    clientes_nuevos INT NOT NULL DEFAULT 0,
    ticket_promedio DECIMAL(12,2) NOT NULL DEFAULT 0.00,
    fecha_calculo DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uk_anio_mes (anio, mes)
);

CREATE TABLE reporte_proveedores_mensual (
    id_reporte INT AUTO_INCREMENT PRIMARY KEY,
    id_proveedor INT NOT NULL,
    anio SMALLINT NOT NULL,
    mes TINYINT NOT NULL,
    unidades_vendidas INT NOT NULL DEFAULT 0,
    ingresos_generados DECIMAL(14,2) NOT NULL DEFAULT 0.00,
    fecha_generacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE log_tamano_bd (
    id_log INT AUTO_INCREMENT PRIMARY KEY,
    nombre_bd VARCHAR(100) NOT NULL,
    tamano_mb DECIMAL(10,2) NOT NULL,
    fecha_registro DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE alertas_fraude (
    id_alerta INT AUTO_INCREMENT PRIMARY KEY,
    id_cliente INT NOT NULL,
    motivo VARCHAR(255) NOT NULL,
    cantidad_intentos INT NOT NULL,
    fecha_deteccion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE log_inconsistencias (
    id_inconsistencia INT AUTO_INCREMENT PRIMARY KEY,
    tipo VARCHAR(100) NOT NULL,
    descripcion VARCHAR(255) NOT NULL,
    id_referencia INT NULL,
    fecha_deteccion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE cupones_cumpleanos (
    id_cupon INT AUTO_INCREMENT PRIMARY KEY,
    id_cliente INT NOT NULL,
    codigo_cupon VARCHAR(50) NOT NULL UNIQUE,
    descuento_porcentaje DECIMAL(5,2) NOT NULL DEFAULT 15.00,
    fecha_generacion DATE NOT NULL,
    usado BOOLEAN NOT NULL DEFAULT FALSE
);

INSERT INTO promociones (codigo, descuento_porcentaje, fecha_inicio, fecha_fin, activo) VALUES
('NAVIDAD15', 15.00, '2026-12-01 00:00:00', '2026-12-31 23:59:59', TRUE),
('OCTUBRE10', 10.00, '2026-10-01 00:00:00', '2026-10-31 23:59:59', TRUE);

INSERT INTO productos (id_categoria, id_proveedor, nombre, descripcion, precio, costo, stock, stock_minimo, sku, peso, ubicacion, vistas, activo, eliminado, fecha_eliminacion) VALUES
(2, 1, 'Portátil Pro 15', 'Portátil 16GB RAM 512GB SSD', 3200000.00, 2400000.00, 18, 5, 'ELEC-POR-001', 1.80, 'Pasillo A1', 420, TRUE, FALSE, NULL),
(2, 1, 'Mouse Inalámbrico Ergo', 'Mouse óptico recargable USB-C', 95000.00, 48000.00, 40, 10, 'ELEC-MOU-002', 0.15, 'Pasillo A2', 310, TRUE, FALSE, NULL),
(2, 1, 'Teclado Mecánico RGB', 'Teclado compacto switches rojos', 260000.00, 150000.00, 4, 8, 'ELEC-TEC-003', 0.85, 'Pasillo A2', 275, TRUE, FALSE, NULL),
(2, 1, 'Audífonos Bluetooth ANC', 'Cancelación activa de ruido', 380000.00, 210000.00, 25, 6, 'ELEC-AUD-004', 0.30, 'Pasillo A3', 510, TRUE, FALSE, NULL),
(2, 1, 'Monitor 27 Pulgadas 4K', 'Panel IPS 60Hz UHD', 1450000.00, 1020000.00, 3, 5, 'ELEC-MON-005', 5.20, 'Pasillo A4', 190, TRUE, FALSE, NULL),
(3, 2, 'Cafetera Espresso', 'Cafetera 15 bares acero inoxidable', 540000.00, 330000.00, 12, 4, 'HOG-CAF-006', 3.40, 'Pasillo B1', 180, TRUE, FALSE, NULL),
(3, 2, 'Licuadora Alta Potencia', 'Vaso de vidrio 1.5L 800W', 230000.00, 135000.00, 2, 5, 'HOG-LIC-007', 2.60, 'Pasillo B1', 145, TRUE, FALSE, NULL),
(3, 2, 'Lámpara LED Escritorio', 'Luz regulable con cargador', 110000.00, 55000.00, 30, 8, 'HOG-LAM-008', 0.70, 'Pasillo B2', 95, TRUE, FALSE, NULL),
(4, 3, 'Chaqueta Impermeable', 'Chaqueta cortavientos unisex', 195000.00, 98000.00, 22, 6, 'ROP-CHA-009', 0.65, 'Pasillo C1', 210, TRUE, FALSE, NULL),
(4, 3, 'Tenis Running Urban', 'Suela amortiguada talla única ref', 280000.00, 155000.00, 14, 5, 'ROP-TEN-010', 0.90, 'Pasillo C2', 340, TRUE, FALSE, NULL),
(4, 3, 'Camiseta Algodón Básica', '100% algodón peinado', 55000.00, 22000.00, 50, 15, 'ROP-CAM-011', 0.20, 'Pasillo C3', 160, TRUE, FALSE, NULL),
(5, 4, 'Mancuernas Ajustables 20kg', 'Set de discos recubiertos', 310000.00, 185000.00, 7, 4, 'DEP-MAN-012', 20.00, 'Pasillo D1', 130, TRUE, FALSE, NULL),
(5, 4, 'Tapete Yoga Antideslizante', 'Grosor 6mm con correa', 85000.00, 38000.00, 20, 6, 'DEP-TAP-013', 1.10, 'Pasillo D2', 88, TRUE, FALSE, NULL),
(5, 4, 'Botella Térmica 1L', 'Acero inoxidable doble pared', 65000.00, 28000.00, 15, 5, 'DEP-BOT-014', 0.40, 'Pasillo D2', 45, TRUE, FALSE, NULL),
(1, 2, 'Organizador Cable Antiguo', 'Modelo descontinuado', 25000.00, 10000.00, 0, 2, 'GEN-ORG-015', 0.10, 'Bodega Z', 12, FALSE, TRUE, '2026-10-15 10:00:00');

INSERT INTO clientes (nombre, apellido, email, contrasena, direccion_envio, ciudad, region, fecha_nacimiento, total_gastado, nivel_lealtad, fecha_ultimo_pedido, id_referido_por, activo, fecha_registro) VALUES
('Laura', 'Gómez', 'laura.gomez@email.com', '$2y$10$hashdemo1', 'Cra 15 #80-20', 'Bogotá', 'Cundinamarca', '1994-12-14', 6780000.00, 'Oro', '2026-12-05 14:20:00', NULL, TRUE, '2025-01-15 10:00:00'),
('Carlos', 'Pérez', 'carlos.perez@email.com', '$2y$10$hashdemo2', 'Cll 10 #42-15', 'Medellín', 'Antioquia', '1990-05-22', 4110000.00, 'Oro', '2026-11-28 19:40:00', 1, TRUE, '2025-02-10 11:30:00'),
('Sofía', 'Martínez', 'sofia.martinez@email.com', '$2y$10$hashdemo3', 'Cra 27 #45-10', 'Bucaramanga', 'Santander', '1997-08-03', 1200000.00, 'Plata', '2026-12-10 16:15:00', 1, TRUE, '2025-04-18 09:00:00'),
('Andrés', 'Rojas', 'andres.rojas@email.com', '$2y$10$hashdemo4', 'Av 6N #22-40', 'Cali', 'Valle del Cauca', '1988-11-12', 1105000.00, 'Plata', '2026-10-20 11:10:00', NULL, TRUE, '2025-07-05 15:45:00'),
('Valentina', 'Díaz', 'valentina.diaz@email.com', '$2y$10$hashdemo5', 'Cll 72 #10-34', 'Bogotá', 'Cundinamarca', '1999-03-29', 655000.00, 'Bronce', '2026-12-02 20:05:00', 2, TRUE, '2025-10-12 13:20:00'),
('Mateo', 'Torres', 'mateo.torres@email.com', '$2y$10$hashdemo6', 'Cra 43A #1-50', 'Medellín', 'Antioquia', '1992-07-19', 540000.00, 'Bronce', '2026-09-14 09:50:00', NULL, TRUE, '2026-01-20 08:15:00'),
('Camila', 'Vargas', 'camila.vargas@email.com', '$2y$10$hashdemo7', 'Cll 36 #20-18', 'Bucaramanga', 'Santander', '1995-01-30', 760000.00, 'Bronce', '2026-11-15 17:30:00', NULL, TRUE, '2026-03-08 16:40:00'),
('Sebastián', 'Castro', 'sebastian.castro@email.com', '$2y$10$hashdemo8', 'Cra 7 #45-90', 'Bogotá', 'Cundinamarca', '1985-09-09', 380000.00, 'Bronce', '2025-06-10 12:00:00', NULL, TRUE, '2025-01-25 14:00:00'),
('Mariana', 'López', 'mariana.lopez@email.com', '$2y$10$hashdemo9', 'Cll 5 #38-12', 'Cali', 'Valle del Cauca', '2000-04-17', 280000.00, 'Bronce', '2026-12-12 18:10:00', 3, TRUE, '2026-05-11 10:10:00'),
('Juan', 'Herrera', 'juan.herrera@email.com', '$2y$10$hashdemo10', 'Cra 33 #51-22', 'Bucaramanga', 'Santander', '1991-06-25', 310000.00, 'Bronce', '2026-08-03 15:00:00', NULL, TRUE, '2026-07-19 11:00:00'),
('Paula', 'Moreno', 'paula.moreno@email.com', '$2y$10$hashdemo11', 'Cll 100 #19-61', 'Bogotá', 'Cundinamarca', '1996-10-05', 0.00, 'Bronce', NULL, NULL, TRUE, '2026-10-01 09:30:00'),
('Diego', 'Ramírez', 'diego.ramirez@email.com', '$2y$10$hashdemo12', 'Cra 70 #44-10', 'Medellín', 'Antioquia', '1989-02-14', 0.00, 'Bronce', NULL, NULL, TRUE, '2026-11-20 17:45:00');

INSERT INTO direcciones_envio (id_cliente, direccion, ciudad, region, es_principal) VALUES
(1, 'Cra 15 #80-20', 'Bogotá', 'Cundinamarca', TRUE),
(2, 'Cll 10 #42-15', 'Medellín', 'Antioquia', TRUE),
(3, 'Cra 27 #45-10', 'Bucaramanga', 'Santander', TRUE),
(4, 'Av 6N #22-40', 'Cali', 'Valle del Cauca', TRUE),
(5, 'Cll 72 #10-34', 'Bogotá', 'Cundinamarca', TRUE);

INSERT INTO ventas (id_cliente, id_sucursal, id_promocion, fecha_venta, estado, total) VALUES
(1, 1, NULL, '2026-01-20 10:15:00', 'Entregado', 3295000.00),
(1, 1, NULL, '2026-05-12 15:30:00', 'Entregado', 190000.00),
(1, 1, 1,    '2026-12-05 14:20:00', 'Entregado', 3295000.00),
(2, 2, NULL, '2026-03-14 19:00:00', 'Entregado', 3460000.00),
(2, 2, NULL, '2026-11-28 19:40:00', 'Enviado',   650000.00),
(3, 3, 2,    '2026-10-15 16:15:00', 'Entregado', 540000.00),
(3, 3, 1,    '2026-12-10 16:15:00', 'Pagado',    660000.00),
(4, 1, 2,    '2026-10-20 11:10:00', 'Entregado', 1105000.00),
(5, 1, NULL, '2026-08-22 20:10:00', 'Entregado', 280000.00),
(5, 1, 1,    '2026-12-02 20:05:00', 'Procesando',375000.00),
(6, 2, NULL, '2026-09-14 09:50:00', 'Entregado', 540000.00),
(7, 3, NULL, '2026-11-15 17:30:00', 'Entregado', 760000.00),
(8, 1, NULL, '2025-06-10 12:00:00', 'Entregado', 380000.00),
(9, 2, 1,    '2026-12-12 18:10:00', 'Pendiente de Pago', 280000.00),
(10,3, NULL, '2026-08-03 15:00:00', 'Entregado', 310000.00),
(4, 1, NULL, '2026-11-05 21:00:00', 'Cancelado', 260000.00);

INSERT INTO detalle_ventas (id_venta, id_producto, cantidad, precio_unitario_congelado) VALUES
(1, 1, 1, 3200000.00),
(1, 2, 1, 95000.00),
(2, 2, 2, 95000.00),
(3, 1, 1, 3200000.00),
(3, 2, 1, 95000.00),
(4, 1, 1, 3200000.00),
(4, 3, 1, 260000.00),
(5, 4, 1, 380000.00),
(5, 2, 1, 95000.00),
(5, 8, 1, 110000.00),
(5, 14,1, 65000.00),
(6, 6, 1, 540000.00),
(7, 4, 1, 380000.00),
(7, 10,1, 280000.00),
(8, 4, 1, 380000.00),
(8, 2, 1, 95000.00),
(8, 9, 2, 195000.00),
(8, 7, 1, 230000.00),
(9, 10,1, 280000.00),
(10,3, 1, 260000.00),
(10,11,1, 55000.00),
(10,14,1, 60000.00), 
(11,6, 1, 540000.00),
(12,4, 2, 380000.00),
(13,4, 1, 380000.00),
(14,10,1, 280000.00),
(15,12,1, 310000.00),
(16,3, 1, 260000.00);

INSERT INTO pagos (id_venta, monto, metodo_pago, estado, fecha_pago) VALUES
(1, 3295000.00, 'Tarjeta', 'Aprobado', '2026-01-20 10:16:00'),
(3, 3295000.00, 'PSE', 'Aprobado', '2026-12-05 14:22:00'),
(7, 660000.00, 'Transferencia', 'Aprobado', '2026-12-10 16:17:00'),
(14, 280000.00, 'Tarjeta', 'Pendiente', '2026-12-12 18:11:00');

INSERT INTO carrito (id_cliente, fecha_creacion, fecha_actualizacion) VALUES
(11, '2026-12-05 10:00:00', '2026-12-05 10:15:00'),
(12, '2026-12-08 18:00:00', '2026-12-08 18:10:00');

INSERT INTO carrito_detalle (id_carrito, id_producto, cantidad) VALUES
(1, 5, 1),
(1, 2, 1),
(2, 13, 2);

INSERT INTO vistas_productos (id_producto, id_cliente, fecha_vista) VALUES
(4, 1, '2026-12-01 11:00:00'),
(4, 3, '2026-12-02 12:00:00'),
(1, 2, '2026-12-03 15:00:00'),
(5, 11, '2026-12-05 10:05:00');


INSERT INTO resenas (id_producto, id_cliente, calificacion, comentario) VALUES
(1, 1, 5, 'Excelente rendimiento y batería muy duradera.'),
(2, 1, 4, 'Cómodo y preciso para trabajar todo el día.'),
(4, 3, 5, 'La cancelación de ruido es increíble.');

INSERT INTO movimientos_stock (id_producto, cantidad_cambio, tipo_movimiento, motivo) VALUES
(1, 20, 'Entrada', 'Inventario inicial'),
(3, -1, 'Ajuste', 'Unidad de exhibición');


INSERT INTO usuario_sucursal (usuario_bd, id_sucursal) VALUES
('admin_user', 1),
('marketing_user', 1),
('inventory_user', 2),
('support_user', 3);

INSERT INTO log_cambios_precio (id_producto, precio_anterior, precio_nuevo, usuario, fecha_cambio) VALUES
(14, 60000.00, 65000.00, 'admin_user@localhost', '2026-04-10 09:00:00');