USE HOSPITAL;
GO

-- obtener id_tipo_rol a partir del nombre del rol
CREATE OR ALTER FUNCTION dbo.fn_obtener_id_rol (@nombre_rol VARCHAR(50))
RETURNS INT
AS
BEGIN
    DECLARE @id_rol INT;

    SELECT @id_rol = id_tipo_rol
    FROM Tipo_rol
    WHERE LOWER(LTRIM(RTRIM(nombre_rol))) = LOWER(LTRIM(RTRIM(@nombre_rol)))
      AND activo = 1;

    RETURN @id_rol;
END;
GO

-- verificar si un correo ya esta registrado (1 = existe, 0 = disponible)
CREATE OR ALTER FUNCTION dbo.fn_correo_existe (@correo VARCHAR(100))
RETURNS BIT
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM usuario
        WHERE LOWER(LTRIM(RTRIM(correo))) = LOWER(LTRIM(RTRIM(@correo)))
    )
        RETURN 1;

    RETURN 0;
END;
GO

-- verificar si una cedula profesional ya esta registrada (1 = existe, 0 = disponible)
CREATE OR ALTER FUNCTION dbo.fn_cedula_existe (@cedula VARCHAR(50))
RETURNS BIT
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM doctor
        WHERE UPPER(LTRIM(RTRIM(cedula_profesional))) = UPPER(LTRIM(RTRIM(@cedula)))
    )
        RETURN 1;

    RETURN 0;
END;
GO

-- calcular el porcentaje de devolucion
CREATE OR ALTER FUNCTION dbo.fn_calcular_reembolso_cancelacion (
    @fecha_cita DATE,
    @hora_cita  TIME(0)
)
RETURNS INT
AS
BEGIN
    DECLARE @fecha_hora_cita DATETIME = DATETIMEFROMPARTS(
        YEAR(@fecha_cita), MONTH(@fecha_cita), DAY(@fecha_cita),
        DATEPART(HOUR, @hora_cita), DATEPART(MINUTE, @hora_cita), DATEPART(SECOND, @hora_cita), 0
    );

    DECLARE @horas_anticipacion INT = DATEDIFF(HOUR, GETDATE(), @fecha_hora_cita);

    IF @horas_anticipacion >= 48
        RETURN 100;
    IF @horas_anticipacion >= 24
        RETURN 50;

    RETURN 0;
END;
GO

-- verificar si el paciente ya tiene una cita con ese doctor
CREATE OR ALTER FUNCTION dbo.fn_paciente_tiene_cita_pendiente_doctor (
    @id_paciente INT,
    @id_doctor   INT
)
RETURNS BIT
AS
BEGIN
    IF EXISTS (
        SELECT 1
        FROM cita
        WHERE id_paciente = @id_paciente
          AND id_doctor = @id_doctor
          AND estado IN ('Programada', 'Confirmada')
    )
        RETURN 1;

    RETURN 0;
END;
GO

-- obtiener el monto a pagar de una cita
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

-- verificae si una hora de inicio (30 min) cae dentro de la jornada del doctor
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

-- verificar si la hora actual eata dentro de los 30 min de una cita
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
--horarios
CREATE OR ALTER FUNCTION dbo.fn_horarios_disponibles_doctorrrrr
(
    @id_doctor INT,
    @fecha DATE
)
RETURNS TABLE
AS
RETURN
(
    WITH Horarios AS
    (
        SELECT CAST(emp.hora_entrada AS DATETIME) AS hora_slot
        FROM doctor d
        INNER JOIN empleados emp
            ON d.num_empleado = emp.num_empleado
        WHERE d.id_doctor = @id_doctor

        UNION ALL

        SELECT DATEADD(MINUTE,30,hora_slot)
        FROM Horarios h
        CROSS JOIN doctor d
        INNER JOIN empleados emp
            ON d.num_empleado = emp.num_empleado
        WHERE d.id_doctor = @id_doctor
          AND DATEADD(MINUTE,30,hora_slot) < CAST(emp.hora_salida AS DATETIME)
    )

    SELECT
        CAST(hora_slot AS TIME(0)) AS hora_disponible
    FROM Horarios
    WHERE NOT EXISTS
    (
        SELECT 1
        FROM cita c
        WHERE c.id_doctor = @id_doctor
            AND c.fecha_cita = @fecha
            AND c.hora_cita = CAST(hora_slot AS TIME(0))
            AND c.estado <> 'Cancelada'
    )
);
GO