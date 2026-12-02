-- ============================================================================
-- PROYECTO: Sistema de Gestión Integral para Spa (Modelo Relacional 4NF)
-- MOTOR: PostgreSQL
-- ============================================================================

-- Limpieza previa para ejecución limpia desde cero
DROP VIEW IF EXISTS vista_estado_reservas CASCADE;
DROP TABLE IF EXISTS pagos CASCADE;
DROP TABLE IF EXISTS detalle_venta_productos CASCADE;
DROP TABLE IF EXISTS ventas_productos CASCADE;
DROP TABLE IF EXISTS productos CASCADE;
DROP TABLE IF EXISTS reserva_servicios CASCADE;
DROP TABLE IF EXISTS reservas CASCADE;
DROP TABLE IF EXISTS especialista_servicios CASCADE;
DROP TABLE IF EXISTS servicios CASCADE;
DROP TABLE IF EXISTS especialistas CASCADE;
DROP TABLE IF EXISTS clientes CASCADE;
DROP TABLE IF EXISTS usuarios CASCADE;

-- ============================================================================
-- 1. CATÁLOGOS MAESTROS Y SEGURIDAD
-- ============================================================================

-- 1. USUARIOS (Recepción y Administradores del sistema)
CREATE TABLE usuarios (
    id_usuario SERIAL PRIMARY KEY,
    nombre_usuario VARCHAR(50) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    rol VARCHAR(20) NOT NULL CHECK (rol IN ('ADMIN', 'RECEPCION')),
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    fecha_creacion TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 2. CLIENTES
CREATE TABLE clientes (
    id_cliente SERIAL PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL,
    apellido VARCHAR(100),
    telefono VARCHAR(20) UNIQUE NOT NULL,
    email VARCHAR(120),
    fecha_nacimiento DATE,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    fecha_registro TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 3. ESPECIALISTAS (Terapeutas / Prestadores de servicio)
CREATE TABLE especialistas (
    id_especialista SERIAL PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL,
    apellido VARCHAR(100),
    especialidad VARCHAR(100),
    activo BOOLEAN NOT NULL DEFAULT TRUE
);

-- 4. SERVICIOS (Catálogo de tratamientos con soporte para múltiples duraciones)
CREATE TABLE servicios (
    id_servicio SERIAL PRIMARY KEY,
    nombre_servicio VARCHAR(150) NOT NULL,
    categoria VARCHAR(100),
    duracion_minutos INT NOT NULL CHECK (duracion_minutos > 0),
    precio_base DECIMAL(10, 2) NOT NULL CHECK (precio_base >= 0),
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT uq_servicio_nombre_duracion UNIQUE (nombre_servicio, duracion_minutos)
);

-- 5. ESPECIALISTA_SERVICIOS (Matriz 4NF: qué servicios puede realizar cada especialista)
CREATE TABLE especialista_servicios (
    id_especialista INT NOT NULL REFERENCES especialistas(id_especialista) ON DELETE CASCADE,
    id_servicio INT NOT NULL REFERENCES servicios(id_servicio) ON DELETE CASCADE,
    PRIMARY KEY (id_especialista, id_servicio)
);

-- ============================================================================
-- 2. MÓDULO DE AGENDAMIENTO Y RESERVAS
-- ============================================================================

-- 6. RESERVAS (Núcleo de la cita)
CREATE TABLE reservas (
    id_reserva SERIAL PRIMARY KEY,
    id_cliente INT NOT NULL REFERENCES clientes(id_cliente) ON DELETE RESTRICT,
    fecha_hora TIMESTAMP NOT NULL,
    estado_reserva VARCHAR(20) NOT NULL DEFAULT 'PROGRAMADA'
        CHECK (estado_reserva IN ('PROGRAMADA', 'EN_PROCESO', 'ATENDIDA', 'CANCELADA', 'NO_ASISTIO')),
    notas TEXT,
    creado_por INT NOT NULL REFERENCES usuarios(id_usuario) ON DELETE RESTRICT,
    fecha_creacion TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 7. RESERVA_SERVICIOS (Detalle 4NF: servicios y especialista asignado por cita)
CREATE TABLE reserva_servicios (
    id_reserva INT NOT NULL REFERENCES reservas(id_reserva) ON DELETE CASCADE,
    id_servicio INT NOT NULL REFERENCES servicios(id_servicio) ON DELETE RESTRICT,
    id_especialista INT NOT NULL REFERENCES especialistas(id_especialista) ON DELETE RESTRICT,
    precio_cobrado DECIMAL(10, 2) NOT NULL CHECK (precio_cobrado >= 0),
    PRIMARY KEY (id_reserva, id_servicio)
);

-- ============================================================================
-- 3. MÓDULO DE INVENTARIO Y PRODUCTOS
-- ============================================================================

-- 8. PRODUCTOS (Catálogo e inventario retail)
CREATE TABLE productos (
    id_producto SERIAL PRIMARY KEY,
    sku VARCHAR(50) UNIQUE,
    nombre_producto VARCHAR(150) NOT NULL,
    descripcion TEXT,
    precio_venta DECIMAL(10, 2) NOT NULL CHECK (precio_venta >= 0),
    stock_actual INT NOT NULL DEFAULT 0 CHECK (stock_actual >= 0),
    stock_minimo INT NOT NULL DEFAULT 5 CHECK (stock_minimo >= 0),
    activo BOOLEAN NOT NULL DEFAULT TRUE
);

-- 9. VENTAS_PRODUCTOS (Ticket de compra de productos)
CREATE TABLE ventas_productos (
    id_venta SERIAL PRIMARY KEY,
    id_cliente INT REFERENCES clientes(id_cliente) ON DELETE RESTRICT,
    id_reserva INT REFERENCES reservas(id_reserva) ON DELETE SET NULL,
    fecha_venta TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    vendedor_id INT NOT NULL REFERENCES usuarios(id_usuario) ON DELETE RESTRICT
);

-- 10. DETALLE_VENTA_PRODUCTOS (Desglose de artículos vendidos)
CREATE TABLE detalle_venta_productos (
    id_venta INT NOT NULL REFERENCES ventas_productos(id_venta) ON DELETE CASCADE,
    id_producto INT NOT NULL REFERENCES productos(id_producto) ON DELETE RESTRICT,
    cantidad INT NOT NULL CHECK (cantidad > 0),
    precio_unitario_cobrado DECIMAL(10, 2) NOT NULL CHECK (precio_unitario_cobrado >= 0),
    PRIMARY KEY (id_venta, id_producto)
);

-- ============================================================================
-- 4. MÓDULO FINANCIERO Y AUDITORÍA
-- ============================================================================

-- 11. PAGOS (Soporta anticipos, liquidaciones y ventas de productos)
CREATE TABLE pagos (
    id_pago SERIAL PRIMARY KEY,
    id_reserva INT REFERENCES reservas(id_reserva) ON DELETE RESTRICT,
    id_venta INT REFERENCES ventas_productos(id_venta) ON DELETE RESTRICT,
    monto DECIMAL(10, 2) NOT NULL CHECK (monto > 0),
    metodo_pago VARCHAR(30) NOT NULL CHECK (metodo_pago IN ('EFECTIVO', 'TARJETA', 'TRANSFERENCIA', 'OTRO')),
    tipo_pago VARCHAR(20) NOT NULL CHECK (tipo_pago IN ('ANTICIPO', 'LIQUIDACION', 'PAGO_UNICO')),
    fecha_pago TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    registrado_por INT NOT NULL REFERENCES usuarios(id_usuario) ON DELETE RESTRICT,
    CONSTRAINT chk_origen_pago CHECK (id_reserva IS NOT NULL OR id_venta IS NOT NULL)
);

-- ============================================================================
-- 5. ÍNDICES DE RENDIMIENTO
-- ============================================================================

CREATE INDEX idx_clientes_telefono ON clientes(telefono);
CREATE INDEX idx_reservas_fecha ON reservas(fecha_hora);
CREATE INDEX idx_reservas_cliente ON reservas(id_cliente);
CREATE INDEX idx_pagos_reserva ON pagos(id_reserva);

-- ============================================================================
-- 6. VISTAS DE CÁLCULO DINÁMICO (3NF)
-- ============================================================================

CREATE OR REPLACE VIEW vista_estado_reservas AS
SELECT 
    r.id_reserva,
    r.fecha_hora,
    c.nombre || ' ' || COALESCE(c.apellido, '') AS cliente,
    c.telefono,
    r.estado_reserva,
    COALESCE(s.total_servicios, 0.00) AS total_cita,
    COALESCE(p.total_pagado, 0.00) AS total_pagado,
    (COALESCE(s.total_servicios, 0.00) - COALESCE(p.total_pagado, 0.00)) AS saldo_pendiente,
    CASE 
        WHEN COALESCE(s.total_servicios, 0.00) = 0 THEN 'SIN_CARGO'
        WHEN COALESCE(p.total_pagado, 0.00) >= COALESCE(s.total_servicios, 0.00) THEN 'PAGADO'
        WHEN COALESCE(p.total_pagado, 0.00) > 0 THEN 'PAGO_PARCIAL'
        ELSE 'PENDIENTE'
    END AS estado_pago
FROM reservas r
JOIN clientes c ON r.id_cliente = c.id_cliente
LEFT JOIN (
    SELECT id_reserva, SUM(precio_cobrado) AS total_servicios
    FROM reserva_servicios
    GROUP BY id_reserva
) s ON r.id_reserva = s.id_reserva
LEFT JOIN (
    SELECT id_reserva, SUM(monto) AS total_pagado
    FROM pagos
    WHERE id_reserva IS NOT NULL
    GROUP BY id_reserva
) p ON r.id_reserva = p.id_reserva;
