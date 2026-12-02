USE HOSPITAL;
GO

-- 1. Costo de consulta por especialidad
IF COL_LENGTH('especialidad', 'costo_consulta') IS NULL
BEGIN
    ALTER TABLE especialidad
    ADD costo_consulta DECIMAL(12, 2) NOT NULL
        CONSTRAINT df_especialidad_costo DEFAULT (500.00);

    ALTER TABLE especialidad
    ADD CONSTRAINT chk_especialidad_costo CHECK (costo_consulta >= 0);
END
GO

-- Tarifas por especialidad 
UPDATE especialidad SET costo_consulta = 450.00 WHERE nombre_especialidad = 'Medicina General';
UPDATE especialidad SET costo_consulta = 600.00 WHERE nombre_especialidad = 'Pediatría';
UPDATE especialidad SET costo_consulta = 850.00 WHERE nombre_especialidad = 'Cardiología';
UPDATE especialidad SET costo_consulta = 750.00 WHERE nombre_especialidad = 'Ginecología';
GO

-- 2. Columnas de reembolso en pago_de_med_serv
IF COL_LENGTH('pago_de_med_serv', 'monto_reembolsado') IS NULL
BEGIN
    ALTER TABLE pago_de_med_serv
    ADD monto_reembolsado DECIMAL(12, 2) NOT NULL
        CONSTRAINT df_pago_monto_reembolsado DEFAULT (0);

    ALTER TABLE pago_de_med_serv
    ADD fecha_reembolso DATETIME NULL;

    ALTER TABLE pago_de_med_serv
    ADD CONSTRAINT chk_pago_monto_reembolsado CHECK (monto_reembolsado >= 0);
END
GO

-- 3. Actualizacion ed vistas de especialidades y citas para exponer costo_consulta
CREATE OR ALTER VIEW dbo.vw_especialidades_activas
AS
SELECT
    id_especialidad,
    nombre_especialidad,
    descripcion,
    costo_consulta
FROM especialidad
WHERE activa = 1;
GO

CREATE OR ALTER VIEW dbo.vw_citas_paciente
AS
SELECT
    c.id_cita,
    c.id_paciente,
    c.id_doctor,
    c.id_servicio,
    c.fecha_cita,
    c.hora_cita,
    c.fecha_solicitud,
    c.motivo_consulta,
    c.fecha_cancelacion,
    c.estado,
    c.estado_pago,
    d.cedula_profesional,
    d.consultorio,
    e.id_especialidad,
    e.nombre_especialidad,
    e.costo_consulta,
    ud.nombre AS doctor_nombre,
    ud.ape_paterno AS doctor_ape_paterno,
    ud.ape_materno AS doctor_ape_materno,
    ISNULL(s.nombre, CONCAT('Consulta - ', e.nombre_especialidad)) AS nombre_servicio,
    COALESCE(s.precio, e.costo_consulta) AS precio_cita,
    dbo.fn_calcular_reembolso_cancelacion(c.fecha_cita, c.hora_cita) AS porcentaje_reembolso_estimado,
    DATEADD(HOUR, 8, c.fecha_solicitud) AS limite_pago_prepago
FROM cita c
INNER JOIN doctor d ON c.id_doctor = d.id_doctor
INNER JOIN usuario ud ON d.id_usuario = ud.id_usuario
INNER JOIN especialidad e ON d.id_especialidad = e.id_especialidad
LEFT JOIN servicios s ON c.id_servicio = s.id_servicio;
GO