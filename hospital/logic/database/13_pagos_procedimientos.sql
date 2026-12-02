USE HOSPITAL;
GO

-- Procedimiento: registra el prepago de una cita dentro de las 8 horas permitidas
CREATE OR ALTER PROCEDURE dbo.sp_pagar_cita
    @id_cita     INT,
    @id_paciente INT,
    @id_usuario  INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @estado_cita VARCHAR(30);
    DECLARE @estado_pago VARCHAR(30);
    DECLARE @fecha_solicitud DATETIME;
    DECLARE @monto DECIMAL(12, 2);
    DECLARE @id_pago_creado INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Ejecuta vencimiento de 8h y no asistencias antes de validar
        EXEC dbo.sp_aplicar_politicas_automaticas_citas;

        SELECT
            @estado_cita = estado,
            @estado_pago = estado_pago,
            @fecha_solicitud = fecha_solicitud
        FROM cita
        WHERE id_cita = @id_cita
          AND id_paciente = @id_paciente;

        IF @estado_cita IS NULL
            THROW 53001, 'La cita no existe o no pertenece a tu cuenta.', 1;

        IF @estado_cita <> 'Programada'
            THROW 53002, 'Solo se pueden pagar citas en estado Programada.', 1;

        IF @estado_pago <> 'Pendiente'
            THROW 53003, 'Esta cita no tiene un pago pendiente.', 1;

        IF DATEDIFF(HOUR, @fecha_solicitud, GETDATE()) >= 8
            THROW 53004, 'El plazo de 8 horas para confirmar el prepago ha expirado y la cita fue cancelada.', 1;

        IF EXISTS (
            SELECT 1
            FROM pago_de_med_serv
            WHERE id_cita = @id_cita
              AND estado_pago = 'Completado'
        )
            THROW 53005, 'Esta cita ya cuenta con un pago completado.', 1;

        SET @monto = dbo.fn_obtener_monto_cita(@id_cita);
        IF @monto <= 0
            THROW 53006, 'No se pudo determinar un monto válido para la cita.', 1;

        -- Al insertar en pago_de_med_serv con estado 'Completado',
        -- trg_sincronizar_estado_pago_cita actualiza automáticamente cita.estado_pago = 'Pagado' y cita.estado = 'Confirmada'
        INSERT INTO pago_de_med_serv (
            id_paciente, id_venta, id_cita, id_usuario,
            fecha_pago, estado_pago, monto, monto_reembolsado
        )
        VALUES (
            @id_paciente,
            NULL,
            @id_cita,
            @id_usuario,
            GETDATE(),
            'Completado',
            @monto,
            0
        );

        SET @id_pago_creado = SCOPE_IDENTITY();

        COMMIT TRANSACTION;

        SELECT
            @id_pago_creado AS id_pago_creado,
            @monto AS monto_pagado;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- Actualización de cancelación: sincroniza reembolso en pago_de_med_serv y cita
CREATE OR ALTER PROCEDURE dbo.sp_cancelar_cita_paciente
    @id_cita              INT,
    @id_paciente          INT,
    @porcentaje_reembolso INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @estado_actual VARCHAR(30);
    DECLARE @estado_pago_actual VARCHAR(30);
    DECLARE @fecha_cita DATE;
    DECLARE @hora_cita TIME(0);
    DECLARE @monto_pagado DECIMAL(12, 2) = 0;
    DECLARE @monto_devuelto DECIMAL(12, 2) = 0;

    BEGIN TRY
        BEGIN TRANSACTION;

        EXEC dbo.sp_aplicar_politicas_automaticas_citas;

        SELECT
            @estado_actual = estado,
            @estado_pago_actual = estado_pago,
            @fecha_cita = fecha_cita,
            @hora_cita = hora_cita
        FROM cita
        WHERE id_cita = @id_cita
          AND id_paciente = @id_paciente;

        IF @estado_actual IS NULL
            THROW 52010, 'La cita no existe o no pertenece a tu cuenta.', 1;

        IF @estado_actual NOT IN ('Programada', 'Confirmada')
            THROW 52011, 'Solo puedes cancelar citas programadas o confirmadas.', 1;

        SET @porcentaje_reembolso = dbo.fn_calcular_reembolso_cancelacion(@fecha_cita, @hora_cita);

        IF @estado_pago_actual = 'Pagado'
        BEGIN
            SELECT TOP 1 @monto_pagado = monto
            FROM pago_de_med_serv
            WHERE id_cita = @id_cita
              AND estado_pago = 'Completado'
            ORDER BY id_pago DESC;

            SET @monto_devuelto = ROUND(@monto_pagado * (@porcentaje_reembolso / 100.0), 2);

            UPDATE pago_de_med_serv
            SET
                estado_pago = CASE WHEN @porcentaje_reembolso > 0 THEN 'Reembolsado' ELSE 'Completado' END,
                monto_reembolsado = @monto_devuelto,
                fecha_reembolso = CASE WHEN @porcentaje_reembolso > 0 THEN GETDATE() ELSE NULL END
            WHERE id_cita = @id_cita
              AND estado_pago = 'Completado';
        END

        UPDATE cita
        SET
            estado = 'Cancelada',
            fecha_cancelacion = GETDATE(),
            estado_pago = CASE
                WHEN @estado_pago_actual = 'Pagado' AND @porcentaje_reembolso > 0 THEN 'Reembolsado'
                WHEN @estado_pago_actual = 'Pagado' AND @porcentaje_reembolso = 0 THEN 'Pagado'
                WHEN @estado_pago_actual = 'Pendiente' THEN 'Cancelado'
                ELSE @estado_pago_actual
            END
        WHERE id_cita = @id_cita;

        COMMIT TRANSACTION;

        SELECT
            @porcentaje_reembolso AS porcentaje_reembolso,
            @monto_devuelto AS monto_reembolsado;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO