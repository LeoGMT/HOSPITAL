USE HOSPITAL;
GO

-- Función: verifica si una hora de inicio (30 min) cae dentro de la jornada del doctor
CREATE OR ALTER FUNCTION dbo.fn_cita_en_jornada_doctor (
    @id_doctor INT,
    @hora_cita TIME(0)
)
RETURNS BIT
AS
BEGIN
    DECLARE @hora_entrada TIME(0);
    DECLARE @hora_salida TIME(0);
    DECLARE @hora_fin_cita TIME(0) = DATEADD(MINUTE, 30, @hora_cita);

    SELECT TOP 1
        @hora_entrada = emp.hora_entrada,
        @hora_salida = emp.hora_salida
    FROM doctor d
    INNER JOIN empleados emp ON d.num_empleado = emp.num_empleado
    WHERE d.id_doctor = @id_doctor;

    IF @hora_entrada IS NULL OR @hora_salida IS NULL
        RETURN 0;

    -- Evita cruce de medianoche si @hora_fin_cita da la vuelta
    IF @hora_fin_cita <= @hora_cita
        RETURN 0;

    IF @hora_cita >= @hora_entrada AND @hora_fin_cita <= @hora_salida
        RETURN 1;

    RETURN 0;
END;
GO

-- Función: verifica si la hora actual está dentro de la ventana de 30 min de una cita
CREATE OR ALTER FUNCTION dbo.fn_cita_en_ventana_completar (
    @fecha_cita DATE,
    @hora_cita  TIME(0)
)
RETURNS BIT
AS
BEGIN
    DECLARE @inicio DATETIME = DATETIMEFROMPARTS(
        YEAR(@fecha_cita), MONTH(@fecha_cita), DAY(@fecha_cita),
        DATEPART(HOUR, @hora_cita), DATEPART(MINUTE, @hora_cita), DATEPART(SECOND, @hora_cita), 0
    );
    DECLARE @fin DATETIME = DATEADD(MINUTE, 30, @inicio);
    DECLARE @ahora DATETIME = GETDATE();

    IF @ahora >= @inicio AND @ahora <= @fin
        RETURN 1;

    RETURN 0;
END;
GO

-- Vista: perfil del doctor (sin exponer datos internos bloqueados para edición libre)
CREATE OR ALTER VIEW dbo.vw_perfil_doctor
AS
SELECT
    d.id_doctor,
    d.id_usuario,
    d.num_empleado,
    d.cedula_profesional,
    d.consultorio,
    d.id_especialidad,
    e.nombre_especialidad,
    e.costo_consulta,
    emp.horario_lab,
    emp.hora_entrada,
    emp.hora_salida,
    emp.dias_laborales,
    u.nombre,
    u.ape_paterno,
    u.ape_materno,
    u.telefono,
    u.correo,
    u.estado AS estado_usuario
FROM doctor d
INNER JOIN usuario u ON d.id_usuario = u.id_usuario
INNER JOIN especialidad e ON d.id_especialidad = e.id_especialidad
LEFT JOIN empleados emp ON d.num_empleado = emp.num_empleado;
GO

-- Vista: citas del doctor con estado de solicitud de cancelación y ventana de 30 min
CREATE OR ALTER VIEW dbo.vw_citas_doctor
AS
SELECT
    c.id_cita,
    c.id_doctor,
    c.id_paciente,
    c.id_servicio,
    c.fecha_cita,
    c.hora_cita,
    DATEADD(MINUTE, 30, CAST(c.hora_cita AS DATETIME)) AS hora_fin_cita,
    c.motivo_consulta,
    c.estado,
    c.estado_pago,
    c.fecha_cancelacion,
    up.nombre AS paciente_nombre,
    up.ape_paterno AS paciente_ape_paterno,
    up.ape_materno AS paciente_ape_materno,
    up.telefono AS paciente_telefono,
    p.tipo_sangre,
    p.sexo,
    ISNULL(s.nombre, CONCAT('Consulta - ', e.nombre_especialidad)) AS concepto_cita,
    COALESCE(s.precio, e.costo_consulta) AS monto_consulta,
    dbo.fn_cita_en_ventana_completar(c.fecha_cita, c.hora_cita) AS puede_completar_ahora,
    sc.id_solicitud_cancelacion,
    sc.estado_solicitud AS estado_solicitud_cancelacion,
    sc.motivo AS motivo_cancelacion,
    sc.observacion_recepcion,
    sc.fecha_solicitud AS fecha_solicitud_cancelacion
FROM cita c
INNER JOIN doctor d ON c.id_doctor = d.id_doctor
INNER JOIN especialidad e ON d.id_especialidad = e.id_especialidad
INNER JOIN paciente p ON c.id_paciente = p.id_paciente
INNER JOIN usuario up ON p.id_usuario = up.id_usuario
LEFT JOIN servicios s ON c.id_servicio = s.id_servicio
OUTER APPLY (
    SELECT TOP 1 s2.*
    FROM dbo.solicitud_cancelacion_cita s2
    WHERE s2.id_cita = c.id_cita
    ORDER BY s2.id_solicitud_cancelacion DESC
) sc;
GO