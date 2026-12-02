USE HOSPITAL;
GO

CREATE OR ALTER TRIGGER dbo.trg_sincronizar_estado_pago_cita
ON pago_de_med_serv
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF TRIGGER_NESTLEVEL() > 1
        RETURN;

    -- Sincroniza cita.estado_pago y confirma la cita si el pago pasa a 'Completado'
    UPDATE c
    SET
        c.estado_pago = CASE i.estado_pago
            WHEN 'Completado'  THEN 'Pagado'
            WHEN 'Reembolsado' THEN 'Reembolsado'
            WHEN 'Cancelado'   THEN 'Cancelado'
            ELSE 'Pendiente'
        END,
        c.estado = CASE
            WHEN i.estado_pago = 'Completado' AND c.estado = 'Programada' THEN 'Confirmada'
            ELSE c.estado
        END
    FROM cita c
    INNER JOIN inserted i ON c.id_cita = i.id_cita
    WHERE i.id_cita IS NOT NULL;
END;
GO