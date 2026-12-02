USE HOSPITAL;
GO

-- 1. Actualiza sp_crear_cita para validar la jornada del doctor
CREATE OR ALTER PROCEDURE dbo.sp_crear_cita
    @id_paciente     INT,
    @id_doctor       INT,
    @id_servicio     INT          = NULL,
    @fecha_cita      DATE,
    @hora_cita       TIME(0),
    @motivo_consulta VARCHAR(255) = NULL
    --@id_cita_creada  INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @fecha_hora_cita DATETIME;
    DECLARE @ahora DATETIME = GETDATE();
    DECLARE @min_permitido DATETIME = DATEADD(HOUR, 48, @ahora);
    DECLARE @max_permitido DATETIME = DATEADD(MONTH, 3, @ahora);
    DECLARE @minutos INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        EXEC dbo.sp_aplicar_politicas_automaticas_citas;

        SET @fecha_hora_cita = DATETIMEFROMPARTS(
            YEAR(@fecha_cita), MONTH(@fecha_cita), DAY(@fecha_cita),
            DATEPART(HOUR, @hora_cita), DATEPART(MINUTE, @hora_cita), DATEPART(SECOND, @hora_cita), 0
        );

        IF @fecha_hora_cita <= @ahora
            THROW 52001, 'No se puede solicitar una cita con fecha u hora pasada.', 1;

        IF @fecha_hora_cita < @min_permitido
            THROW 52002, 'La cita debe agendarse con al menos 48 horas de anticipación.', 1;

        IF @fecha_hora_cita > @max_permitido
            THROW 52003, 'La cita no puede agendarse con más de 3 meses de anticipación.', 1;

        SET @minutos = DATEPART(MINUTE, @hora_cita);
        IF @minutos NOT IN (0, 30) OR DATEPART(SECOND, @hora_cita) <> 0
            THROW 52004, 'Cada cita tiene duración de 30 minutos; selecciona un horario en intervalos de media hora.', 1;

        IF NOT EXISTS (SELECT 1 FROM paciente WHERE id_paciente = @id_paciente)
            THROW 52005, 'El paciente indicado no existe.', 1;

        IF NOT EXISTS (
            SELECT 1
            FROM doctor d
            INNER JOIN usuario u ON d.id_usuario = u.id_usuario
            WHERE d.id_doctor = @id_doctor AND u.estado = 'Activo'
        )
            THROW 52006, 'El doctor seleccionado no está disponible.', 1;

        IF dbo.fn_cita_en_jornada_doctor(@id_doctor, @hora_cita) = 0
            THROW 52013, 'El horario seleccionado está fuera de la jornada laboral del doctor.', 1;

        IF dbo.fn_paciente_tiene_cita_pendiente_doctor(@id_paciente, @id_doctor) = 1
            THROW 52007, 'Ya cuentas con una cita pendiente con este doctor. Debes concluirla o cancelarla antes de solicitar otra.', 1;

        IF EXISTS (
            SELECT 1
            FROM cita
            WHERE id_doctor = @id_doctor
              AND fecha_cita = @fecha_cita
              AND hora_cita = @hora_cita
              AND estado IN ('Programada', 'Confirmada')
        )
            THROW 52008, 'Ese horario ya está ocupado para el doctor seleccionado.', 1;

        IF @id_servicio IS NOT NULL
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM servicios WHERE id_servicio = @id_servicio AND estado = 'Activo')
                THROW 52009, 'El servicio seleccionado no existe o está inactivo.', 1;
        END

        INSERT INTO cita (
            id_paciente, id_doctor, id_servicio, fecha_cita, hora_cita,
            fecha_solicitud, motivo_consulta, estado, estado_pago
        )
        VALUES (
            @id_paciente,
            @id_doctor,
            @id_servicio,
            @fecha_cita,
            @hora_cita,
            @ahora,
            NULLIF(LTRIM(RTRIM(@motivo_consulta)), ''),
            'Programada',
            'Pendiente'
        );

        DECLARE @id_cita_creada INT;

        SET @id_cita_creada = SCOPE_IDENTITY();

        COMMIT TRANSACTION;

        SELECT @id_cita_creada AS id_cita_creada;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- 2. Actualiza datos no sensibles del doctor (teléfono, consultorio, horario laboral)
CREATE OR ALTER PROCEDURE dbo.sp_actualizar_perfil_doctor
    @id_doctor    INT,
    @id_usuario   INT,
    @telefono     VARCHAR(30)  = NULL,
    @consultorio  VARCHAR(50),
    @hora_entrada TIME(0),
    @hora_salida  TIME(0),
    @horario_lab  VARCHAR(100) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @num_empleado INT;
    DECLARE @horario_texto VARCHAR(100);

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @num_empleado = num_empleado
        FROM doctor
        WHERE id_doctor = @id_doctor AND id_usuario = @id_usuario;

        IF @num_empleado IS NULL
            THROW 54002, 'Perfil de doctor no encontrado.', 1;

        IF @hora_salida <= @hora_entrada
            THROW 54003, 'La hora de salida debe ser mayor que la hora de entrada.', 1;

        SET @horario_texto = COALESCE(
            NULLIF(LTRIM(RTRIM(@horario_lab)), ''),
            CONCAT(CONVERT(varchar(5), @hora_entrada, 108), ' - ', CONVERT(varchar(5), @hora_salida, 108))
        );

        UPDATE usuario
        SET telefono = NULLIF(LTRIM(RTRIM(@telefono)), '')
        WHERE id_usuario = @id_usuario;

        UPDATE doctor
        SET consultorio = LTRIM(RTRIM(@consultorio))
        WHERE id_doctor = @id_doctor;

        UPDATE empleados
        SET
            hora_entrada = @hora_entrada,
            hora_salida = @hora_salida,
            horario_lab = @horario_texto
        WHERE num_empleado = @num_empleado;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- 3. Marca una cita como Completada únicamente dentro de su ventana de 30 minutos
CREATE OR ALTER PROCEDURE dbo.sp_completar_cita_doctor
    @id_cita   INT,
    @id_doctor INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @estado_actual VARCHAR(30);
    DECLARE @fecha_cita DATE;
    DECLARE @hora_cita TIME(0);

    BEGIN TRY
        BEGIN TRANSACTION;

        EXEC dbo.sp_aplicar_politicas_automaticas_citas;

        SELECT
            @estado_actual = estado,
            @fecha_cita = fecha_cita,
            @hora_cita = hora_cita
        FROM cita
        WHERE id_cita = @id_cita AND id_doctor = @id_doctor;

        IF @estado_actual IS NULL
            THROW 54004, 'La cita no existe o no pertenece a este doctor.', 1;

        IF @estado_actual NOT IN ('Programada', 'Confirmada')
            THROW 54005, 'Solo se pueden completar citas activas (Programada o Confirmada).', 1;

        IF dbo.fn_cita_en_ventana_completar(@fecha_cita, @hora_cita) = 0
            THROW 54006, 'Solo puedes marcar la cita como completada dentro de su duración de 30 minutos.', 1;

        UPDATE cita
        SET estado = 'Completada'
        WHERE id_cita = @id_cita;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- 4. Solicita cancelación de cita a un recepcionista activo en su horario laboral
CREATE OR ALTER PROCEDURE dbo.sp_solicitar_cancelacion_cita_doctor
    @id_cita      INT,
    @id_doctor    INT,
    @motivo       VARCHAR(255),
    @id_solicitud INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @estado_cita VARCHAR(30);
    DECLARE @hora_actual TIME(0) = CAST(GETDATE() AS TIME(0));
    DECLARE @id_rec_en_turno INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        EXEC dbo.sp_aplicar_politicas_automaticas_citas;

        SELECT @estado_cita = estado
        FROM cita
        WHERE id_cita = @id_cita AND id_doctor = @id_doctor;

        IF @estado_cita IS NULL
            THROW 54007, 'La cita no existe o no pertenece a este doctor.', 1;

        IF @estado_cita NOT IN ('Programada', 'Confirmada')
            THROW 54008, 'Solo se puede solicitar cancelación de citas Programadas o Confirmadas.', 1;

        IF @motivo IS NULL OR LTRIM(RTRIM(@motivo)) = ''
            THROW 54009, 'Debes indicar el motivo de la petición de cancelación.', 1;

        IF EXISTS (
            SELECT 1
            FROM dbo.solicitud_cancelacion_cita
            WHERE id_cita = @id_cita AND estado_solicitud = 'Pendiente'
        )
            THROW 54010, 'Ya existe una petición de cancelación pendiente de revisión para esta cita.', 1;

        -- Busca recepcionista activo en su horario laboral actual
        SELECT TOP 1 @id_rec_en_turno = r.id_recepcionista
        FROM recepcionista r
        INNER JOIN usuario u ON r.id_usuario = u.id_usuario
        INNER JOIN empleados emp ON r.num_empleado = emp.num_empleado
        WHERE r.estado = 'Activo'
          AND u.estado = 'Activo'
          AND @hora_actual >= emp.hora_entrada
          AND @hora_actual <= emp.hora_salida
        ORDER BY r.id_recepcionista ASC;

        IF @id_rec_en_turno IS NULL
            THROW 54011, 'No hay ningún recepcionista activo dentro de su horario laboral en este momento para atender la solicitud.', 1;

        INSERT INTO dbo.solicitud_cancelacion_cita (
            id_cita, id_doctor, id_recepcionista_asignada, motivo, estado_solicitud
        )
        VALUES (
            @id_cita, @id_doctor, @id_rec_en_turno, LTRIM(RTRIM(@motivo)), 'Pendiente'
        );

        SET @id_solicitud = SCOPE_IDENTITY();

        COMMIT TRANSACTION;

        SELECT @id_solicitud AS id_solicitud, @id_rec_en_turno AS id_recepcionista_asignada;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- 5. Procedimiento preparado para Recepcionista: aprueba o rechaza solicitud de cancelación
-- Al aprobar: cancela la cita y reembolsa 100% del costo de la consulta al paciente
CREATE OR ALTER PROCEDURE dbo.sp_resolver_solicitud_cancelacion_recepcion
    @id_solicitud   INT,
    @id_recepcionista INT,
    @aprobar        BIT,
    @observacion    VARCHAR(255) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @id_cita INT;
    DECLARE @estado_sol VARCHAR(25);
    DECLARE @id_paciente INT;
    DECLARE @monto_consulta DECIMAL(12, 2);
    DECLARE @estado_pago_cita VARCHAR(30);

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT
            @id_cita = id_cita,
            @estado_sol = estado_solicitud
        FROM dbo.solicitud_cancelacion_cita
        WHERE id_solicitud_cancelacion = @id_solicitud;

        IF @id_cita IS NULL
            THROW 54012, 'La solicitud de cancelación no existe.', 1;

        IF @estado_sol <> 'Pendiente'
            THROW 54013, 'Esta solicitud ya fue resuelta anteriormente.', 1;

        IF NOT EXISTS (SELECT 1 FROM recepcionista WHERE id_recepcionista = @id_recepcionista AND estado = 'Activo')
            THROW 54014, 'Recepcionista no válido o inactivo.', 1;

        IF @aprobar = 1
        BEGIN
            SELECT
                @id_paciente = id_paciente,
                @estado_pago_cita = estado_pago
            FROM cita
            WHERE id_cita = @id_cita;

            SET @monto_consulta = dbo.fn_obtener_monto_cita(@id_cita);

            IF @estado_pago_cita = 'Pagado'
            BEGIN
                UPDATE pago_de_med_serv
                SET
                    estado_pago = 'Reembolsado',
                    monto_reembolsado = monto,
                    fecha_reembolso = GETDATE()
                WHERE id_cita = @id_cita
                  AND estado_pago = 'Completado';

                -- Si no existía fila completada pero sí estaba marcada como Pagado, registra reembolso
                IF @@ROWCOUNT = 0 AND @monto_consulta > 0
                BEGIN
                    INSERT INTO pago_de_med_serv (
                        id_paciente, id_venta, id_cita, id_usuario,
                        fecha_pago, estado_pago, monto, monto_reembolsado, fecha_reembolso
                    )
                    SELECT
                        @id_paciente, NULL, @id_cita, u.id_usuario,
                        GETDATE(), 'Reembolsado', @monto_consulta, @monto_consulta, GETDATE()
                    FROM recepcionista r
                    INNER JOIN usuario u ON r.id_usuario = u.id_usuario
                    WHERE r.id_recepcionista = @id_recepcionista;
                END
            END

            UPDATE cita
            SET
                estado = 'Cancelada',
                fecha_cancelacion = GETDATE(),
                estado_pago = CASE
                    WHEN @estado_pago_cita = 'Pagado' THEN 'Reembolsado'
                    WHEN @estado_pago_cita = 'Pendiente' THEN 'Cancelado'
                    ELSE @estado_pago_cita
                END
            WHERE id_cita = @id_cita;

            UPDATE dbo.solicitud_cancelacion_cita
            SET
                estado_solicitud = 'Aprobada',
                id_recepcionista_resolutor = @id_recepcionista,
                fecha_resolucion = GETDATE(),
                observacion_recepcion = COALESCE(NULLIF(LTRIM(RTRIM(@observacion)), ''), 'Cancelación aprobada; reembolso del 100% aplicado.')
            WHERE id_solicitud_cancelacion = @id_solicitud;
        END
        ELSE
        BEGIN
            UPDATE dbo.solicitud_cancelacion_cita
            SET
                estado_solicitud = 'Rechazada',
                id_recepcionista_resolutor = @id_recepcionista,
                fecha_resolucion = GETDATE(),
                observacion_recepcion = COALESCE(NULLIF(LTRIM(RTRIM(@observacion)), ''), 'Solicitud rechazada por recepción.')
            WHERE id_solicitud_cancelacion = @id_solicitud;
        END

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO