USE HOSPITAL;
GO

-- 1. Horario estructurado en empleados para validar jornadas (doctor y recepcionista)
IF COL_LENGTH('empleados', 'hora_entrada') IS NULL
BEGIN
    ALTER TABLE empleados
    ADD hora_entrada TIME(0) NOT NULL
        CONSTRAINT df_empleados_hora_entrada DEFAULT ('08:00:00');
END
GO

IF COL_LENGTH('empleados', 'hora_salida') IS NULL
BEGIN
    ALTER TABLE empleados
    ADD hora_salida TIME(0) NOT NULL
        CONSTRAINT df_empleados_hora_salida DEFAULT ('16:00:00');
END
GO

IF COL_LENGTH('empleados', 'dias_laborales') IS NULL
BEGIN
    ALTER TABLE empleados
    ADD dias_laborales VARCHAR(60) NOT NULL
        CONSTRAINT df_empleados_dias_laborales DEFAULT ('Lunes a Viernes');
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'chk_empleados_rango_horario')
BEGIN
    ALTER TABLE empleados
    ADD CONSTRAINT chk_empleados_rango_horario
        CHECK (hora_salida > hora_entrada);
END
GO

-- 2. Garantizar un único registro de doctor por usuario (1 especialidad activa a la vez)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'uq_doctor_id_usuario')
BEGIN
    CREATE UNIQUE INDEX uq_doctor_id_usuario
        ON doctor (id_usuario);
END
GO

-- 3. Tabla de solicitudes de cancelación de cita por doctor (aprobada por recepcionista en turno)
IF OBJECT_ID('dbo.solicitud_cancelacion_cita', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.solicitud_cancelacion_cita (
        id_solicitud_cancelacion INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        id_cita                  INT NOT NULL,
        id_doctor                INT NOT NULL,
        id_recepcionista_asignada INT NULL,
        id_recepcionista_resolutor INT NULL,
        motivo                   VARCHAR(255) NOT NULL,
        estado_solicitud         VARCHAR(25) NOT NULL DEFAULT 'Pendiente',
        fecha_solicitud          DATETIME NOT NULL DEFAULT GETDATE(),
        fecha_resolucion         DATETIME NULL,
        observacion_recepcion    VARCHAR(255) NULL,
        CONSTRAINT chk_sol_canc_estado CHECK (estado_solicitud IN ('Pendiente', 'Aprobada', 'Rechazada')),
        CONSTRAINT fk_sol_canc_cita FOREIGN KEY (id_cita) REFERENCES cita(id_cita)
            ON UPDATE CASCADE,
        CONSTRAINT fk_sol_canc_doctor FOREIGN KEY (id_doctor) REFERENCES doctor(id_doctor),
        CONSTRAINT fk_sol_canc_rec_asig FOREIGN KEY (id_recepcionista_asignada) REFERENCES recepcionista(id_recepcionista),
        CONSTRAINT fk_sol_canc_rec_res FOREIGN KEY (id_recepcionista_resolutor) REFERENCES recepcionista(id_recepcionista)
    );
END
GO

-- Solo una solicitud Pendiente por cita a la vez
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'uq_sol_canc_cita_pendiente')
BEGIN
    CREATE UNIQUE INDEX uq_sol_canc_cita_pendiente
        ON dbo.solicitud_cancelacion_cita (id_cita)
        WHERE estado_solicitud = 'Pendiente';
END
GO