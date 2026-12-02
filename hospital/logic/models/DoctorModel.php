<?php

require_once __DIR__ . '/../config/conexion.php';

class DoctorModel
{
    private PDO $db;

    public function __construct(?PDO $conexion = null)
    {
        $this->db = $conexion ?? obtenerConexion();
    }

    public function obtenerPerfilPorUsuario(int $idUsuario): ?array
    {
        $sql = "SELECT TOP 1 *
                FROM dbo.vw_perfil_doctor
                WHERE id_usuario = :id_usuario";

        $stmt = $this->db->prepare($sql);
        $stmt->bindValue(':id_usuario', $idUsuario, PDO::PARAM_INT);
        $stmt->execute();

        $perfil = $stmt->fetch();
        return $perfil ?: null;
    }

    public function obtenerCitasDoctor(int $idDoctor): array
    {
        $this->db->exec("EXEC dbo.sp_aplicar_politicas_automaticas_citas");

        $sql = "SELECT *
                FROM dbo.vw_citas_doctor
                WHERE id_doctor = :id_doctor
                ORDER BY fecha_cita ASC, hora_cita ASC";

        $stmt = $this->db->prepare($sql);
        $stmt->bindValue(':id_doctor', $idDoctor, PDO::PARAM_INT);
        $stmt->execute();

        return $stmt->fetchAll();
    }

    public function completarCita(int $idCita, int $idDoctor): void
    {
        $sql = "EXEC dbo.sp_completar_cita_doctor
                    @id_cita   = :id_cita,
                    @id_doctor = :id_doctor";

        $stmt = $this->db->prepare($sql);
        $stmt->bindValue(':id_cita', $idCita, PDO::PARAM_INT);
        $stmt->bindValue(':id_doctor', $idDoctor, PDO::PARAM_INT);
        $stmt->execute();
    }

    public function solicitarCancelacionCita(int $idCita, int $idDoctor, string $motivo): array
    {
        $sql = "EXEC dbo.sp_solicitar_cancelacion_cita_doctor
                    @id_cita   = :id_cita,
                    @id_doctor = :id_doctor,
                    @motivo    = :motivo";

        $stmt = $this->db->prepare($sql);
        $stmt->bindValue(':id_cita', $idCita, PDO::PARAM_INT);
        $stmt->bindValue(':id_doctor', $idDoctor, PDO::PARAM_INT);
        $stmt->bindValue(':motivo', $motivo, PDO::PARAM_STR);
        $stmt->execute();

        $fila = $stmt->fetch();
        return $fila ?: ['id_solicitud' => 0, 'id_recepcionista_asignada' => 0];
    }

    public function actualizarPerfil(int $idDoctor, int $idUsuario, array $datos): void
    {
        $sql = "EXEC dbo.sp_actualizar_perfil_doctor
                    @id_doctor    = :id_doctor,
                    @id_usuario   = :id_usuario,
                    @telefono     = :telefono,
                    @consultorio  = :consultorio,
                    @hora_entrada = :hora_entrada,
                    @hora_salida  = :hora_salida,
                    @horario_lab  = :horario_lab";

        $entrada = $datos['hora_entrada'];
        $salida  = $datos['hora_salida'];
        if (strlen($entrada) === 5) $entrada .= ':00';
        if (strlen($salida) === 5)  $salida .= ':00';

        $stmt = $this->db->prepare($sql);
        $stmt->bindValue(':id_doctor', $idDoctor, PDO::PARAM_INT);
        $stmt->bindValue(':id_usuario', $idUsuario, PDO::PARAM_INT);
        $stmt->bindValue(':telefono', ($datos['telefono'] ?? '') !== '' ? $datos['telefono'] : null, PDO::PARAM_STR);
        $stmt->bindValue(':consultorio', $datos['consultorio'], PDO::PARAM_STR);
        $stmt->bindValue(':hora_entrada', $entrada, PDO::PARAM_STR);
        $stmt->bindValue(':hora_salida', $salida, PDO::PARAM_STR);
        $stmt->bindValue(':horario_lab', ($datos['horario_lab'] ?? '') !== '' ? $datos['horario_lab'] : null, PDO::PARAM_STR);
        $stmt->execute();
    }
}