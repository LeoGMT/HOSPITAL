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