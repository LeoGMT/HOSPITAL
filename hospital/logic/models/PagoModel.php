<?php

require_once __DIR__ . '/../config/conexion.php';

class PagoModel
{
    private PDO $db;

    public function __construct(?PDO $conexion = null)
    {
        $this->db = $conexion ?? obtenerConexion();
    }

    /**
     * Obtiene las citas del paciente que tienen pago pendiente y siguen vigentes (< 8 horas).
     */
    public function obtenerCitasPendientesPago(int $idPaciente): array
    {
        $this->db->exec("EXEC dbo.sp_aplicar_politicas_automaticas_citas");

        $sql = "SELECT
                    id_cita,
                    fecha_cita,
                    hora_cita,
                    fecha_solicitud,
                    limite_pago_prepago,
                    nombre_especialidad,
                    consultorio,
                    doctor_nombre,
                    doctor_ape_paterno,
                    doctor_ape_materno,
                    nombre_servicio,
                    precio_cita,
                    estado,
                    estado_pago
                FROM dbo.vw_citas_paciente
                WHERE id_paciente = :id_paciente
                  AND estado = 'Programada'
                  AND estado_pago = 'Pendiente'
                ORDER BY limite_pago_prepago ASC";

        $stmt = $this->db->prepare($sql);
        $stmt->bindValue(':id_paciente', $idPaciente, PDO::PARAM_INT);
        $stmt->execute();

        return $stmt->fetchAll();
    }

    /**
     * Registra el pago de una cita ejecutando dbo.sp_pagar_cita.
     */
    public function pagarCita(int $idCita, int $idPaciente, int $idUsuario): array
    {
        $sql = "EXEC dbo.sp_pagar_cita
                    @id_cita     = :id_cita,
                    @id_paciente = :id_paciente,
                    @id_usuario  = :id_usuario";

        $stmt = $this->db->prepare($sql);
        $stmt->bindValue(':id_cita', $idCita, PDO::PARAM_INT);
        $stmt->bindValue(':id_paciente', $idPaciente, PDO::PARAM_INT);
        $stmt->bindValue(':id_usuario', $idUsuario, PDO::PARAM_INT);
        $stmt->execute();

        $resultado = $stmt->fetch();
        return $resultado ?: ['id_pago_creado' => 0, 'monto_pagado' => 0];
    }

    /**
     * Obtiene el historial de pagos y reembolsos de citas del paciente.
     */
    public function obtenerHistorialPagosPaciente(int $idPaciente): array
    {
        $sql = "SELECT *
                FROM dbo.vw_pagos_citas_paciente
                WHERE id_paciente = :id_paciente
                ORDER BY fecha_pago DESC";

        $stmt = $this->db->prepare($sql);
        $stmt->bindValue(':id_paciente', $idPaciente, PDO::PARAM_INT);
        $stmt->execute();

        return $stmt->fetchAll();
    }
}