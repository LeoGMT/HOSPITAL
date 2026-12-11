USE HOSPITAL;
GO

-- Vista para inicio de sesion por correo 
CREATE OR ALTER VIEW dbo.vw_auth_por_correo
AS
SELECT
    u.id_usuario,
    u.id_tipo_rol,
    r.nombre_rol,
    u.nombre,
    u.ape_paterno,
    u.ape_materno,
    u.telefono,
    u.correo,
    u.contrasena_hash,
    u.estado AS estado_usuario,
    d.id_doctor,
    d.cedula_profesional,
    d.consultorio,
    d.id_especialidad,
    p.id_paciente,
    a.id_admin,
    a.nivel_acceso,
    rec.id_recepcionista,
    rec.estado AS estado_recepcionista
FROM usuario u
INNER JOIN Tipo_rol r ON u.id_tipo_rol = r.id_tipo_rol
LEFT JOIN doctor d ON u.id_usuario = d.id_usuario
LEFT JOIN paciente p ON u.id_usuario = p.id_usuario
LEFT JOIN admin a ON u.id_usuario = a.id_usuario
LEFT JOIN recepcionista rec ON u.id_usuario = rec.id_usuario;
GO

-- Vista exclusiva para inicio de sesion de doctores mediante cedula profesional
CREATE OR ALTER VIEW dbo.vw_auth_doctor_cedula
AS
SELECT
    u.id_usuario,
    u.id_tipo_rol,
    r.nombre_rol,
    u.nombre,
    u.ape_paterno,
    u.ape_materno,
    u.telefono,
    u.correo,
    u.contrasena_hash,
    u.estado AS estado_usuario,
    d.id_doctor,
    d.num_empleado,
    d.cedula_profesional,
    d.consultorio,
    d.id_especialidad,
    e.nombre_especialidad
FROM doctor d
INNER JOIN usuario u ON d.id_usuario = u.id_usuario
INNER JOIN Tipo_rol r ON u.id_tipo_rol = r.id_tipo_rol
INNER JOIN especialidad e ON d.id_especialidad = e.id_especialidad;
GO

-- Vista de doctores con su especialidad y usuario
CREATE OR ALTER VIEW dbo.vw_doctores_por_especialidad
AS
SELECT
    d.id_doctor,
    d.id_usuario,
    d.id_especialidad,
    e.nombre_especialidad,
    d.cedula_profesional,
    d.consultorio,
    emp.horario_lab,
    u.nombre,
    u.ape_paterno,
    u.ape_materno,
    u.estado AS estado_usuario
FROM doctor d
INNER JOIN especialidad e ON d.id_especialidad = e.id_especialidad
INNER JOIN usuario u ON d.id_usuario = u.id_usuario
LEFT JOIN empleados emp ON d.num_empleado = emp.num_empleado
WHERE u.estado = 'Activo'
  AND e.activa = 1;
GO

--vistas de especialidades acticas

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

--vista de citas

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

-- Vista de perfil del doctor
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

-- Vista de citas del doctor con estado de solicitud de cancelacion y ventana de 30 min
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

-- Vista del historial de pagos y reembolsos de citas del paciente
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