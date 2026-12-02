USE HOSPITAL;
GO

-- Trigger: impide que un doctor modifique datos sensibles (num_empleado, cedula_profesional, id_especialidad, id_usuario)
CREATE OR ALTER TRIGGER dbo.trg_doctor_proteger_datos_sensibles
ON doctor
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF TRIGGER_NESTLEVEL() > 1
        RETURN;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN deleted d ON i.id_doctor = d.id_doctor
        WHERE i.id_usuario <> d.id_usuario
           OR i.num_empleado <> d.num_empleado
           OR i.cedula_profesional <> d.cedula_profesional
           OR i.id_especialidad <> d.id_especialidad
           OR i.especialidad <> d.especialidad
    )
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 54001, 'No está permitido modificar datos sensibles del doctor (número de empleado, cédula profesional o especialidad).', 1;
    END
END;
GO