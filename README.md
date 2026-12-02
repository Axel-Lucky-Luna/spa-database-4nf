# Sistema de Gestión de Reservas e Inventario para Spa (PostgreSQL - 4NF)

Diseño e implementación de una base de datos relacional normalizada hasta **Cuarta Forma Normal (4NF)** para sustituir flujos operativos manuales basados en hojas de cálculo planas. (solo el esquema y tablas pues los datos son privados)

## Diagrama Entidad-Relación (DER)

![Diagrama Entidad Relación](diagrama_er.PNG)

## Arquitectura y Decisiones de Diseño

* **Normalización hasta 4NF:**
  * **1NF:** Eliminación de grupos repetitivos y unificación de formatos de fecha, teléfono y texto mediante preprocesamiento en Python.
  * **2NF y 3NF:** Separación de catálogos maestros (`clientes`, `servicios`, `especialistas`) y preservación del precio histórico en `reserva_servicios.precio_cobrado` frente al `precio_base` del catálogo.
  * **4NF:** Descomposición de dependencias multivaluadas independientes mediante las tablas asociativas `especialista_servicios` (matriz de capacidades por terapeuta) y `reserva_servicios` (asignación independiente de tratamientos y especialistas por cita).
* **Integridad y Prevención de Anomalías:**
  * **Soft Delete (`activo`):** Implementación de borrado lógico en catálogos críticos para conservar la integridad referencial del historial financiero y operativo.
  * **Derivación Dinámica (`vista_estado_reservas`):** Cálculo en tiempo real de `total_cita`, `total_pagado`, `saldo_pendiente` y `estado_pago` mediante una Vista SQL, evitando almacenar datos calculados redundantes.
* **Escalabilidad:** Estructura preparada para la gestión futura de inventario retail (`productos`, `ventas_productos`, `detalle_venta_productos`) unificada en una sola tabla transaccional de `pagos`.

## Contenido del Repositorio

* `schema.sql`: Script DDL completo para PostgreSQL (11 tablas, restricciones de integridad `CHECK` / `UNIQUE` y vista de estados financieros).
* `diagrama_er.png`: Esquema físico generado desde DBeaver.
