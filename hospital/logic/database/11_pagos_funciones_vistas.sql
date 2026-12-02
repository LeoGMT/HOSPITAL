USE HOSPITAL;
GO

-- Función: obtiene el monto a pagar de una cita (precio del servicio si existe, o costo_consulta de la especialidad)
CREATE OR ALTER FUNCTION dbo.fn_obtener_monto_cita (@id_cita INT)
RETURNS DECIMAL(12, 2)
AS
BEGIN
    DECLARE @monto DECIMAL(12, 2);

    SELECT @monto = COALESCE(s.precio, e.costo_consulta)
    FROM cita c
    INNER JOIN doctor d ON c.id_doctor = d.id_doctor
    INNER JOIN especialidad e ON d.id_especialidad = e.id_especialidad
    LEFT JOIN servicios s ON c.id_servicio = s.id_servicio
    WHERE c.id_cita = @id_cita;

    RETURN ISNULL(@monto, 0);
END;
GO

-- Vista: historial unificado de pagos y reembolsos de citas del paciente
CREATE OR ALTER VIEW dbo.vw_pagos_citas_paciente
AS
SELECT
    p.id_pago,
    p.id_paciente,
    p.id_cita,
    p.id_usuario,
    p.fecha_pago,
    p.estado_pago AS estado_pago_registro,
    c.estado_pago AS estado_pago_cita,
    c.estado AS estado_cita,
    p.monto,
    p.monto_reembolsado,
    p.fecha_reembolso,
    c.fecha_cita,
    c.hora_cita,
    e.nombre_especialidad,
    d.consultorio,
    ud.nombre AS doctor_nombre,
    ud.ape_paterno AS doctor_ape_paterno,
    ud.ape_materno AS doctor_ape_materno
FROM pago_de_med_serv p
INNER JOIN cita c ON p.id_cita = c.id_cita
INNER JOIN doctor d ON c.id_doctor = d.id_doctor
INNER JOIN usuario ud ON d.id_usuario = ud.id_usuario
INNER JOIN especialidad e ON d.id_especialidad = e.id_especialidad
WHERE p.id_cita IS NOT NULL;
GO