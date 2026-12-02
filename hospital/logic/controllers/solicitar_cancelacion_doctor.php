<?php

require_once __DIR__ . '/../config/config.php';
require_once __DIR__ . '/../functions/sesion_functions.php';
require_once __DIR__ . '/../middleware/rol_middleware.php';
require_once __DIR__ . '/../models/DoctorModel.php';

requerirDoctor();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    header('Location: ' . BASE_URL . '/views/doctor_citas.php');
    exit;
}

$usuario  = obtenerUsuarioSesion();
$idDoctor = (int) ($usuario['id_doctor'] ?? 0);

// Plantilla de lectura desde $_POST
$idCita = isset($_POST['id_cita']) ? (int) $_POST['id_cita'] : 0;
$motivo = trim((string) ($_POST['motivo_cancelacion'] ?? ''));

if ($idDoctor <= 0 || $idCita <= 0 || $motivo === '') {
    setFlash('doctor_error', 'Debes seleccionar una cita y escribir el motivo de la petición de cancelación.');
    header('Location: ' . BASE_URL . '/views/doctor_citas.php');
    exit;
}

try {
    $modelo = new DoctorModel();
    $res = $modelo->solicitarCancelacionCita($idCita, $idDoctor, $motivo);
    setFlash(
        'doctor_exito',
        "Petición de cancelación #{$res['id_solicitud']} enviada a recepcionista activo en turno (ID Recepcionista: {$res['id_recepcionista_asignada']}). Queda sujeta a aprobación."
    );
} catch (PDOException $e) {
    $msg = $e->getMessage();
    if (preg_match('/\[SQL Server\](.+?)(?:\s*\(severity|\s*\[|$)/', $msg, $m)) {
        setFlash('doctor_error', trim($m[1]));
    } else {
        setFlash('doctor_error', 'No se pudo enviar la petición de cancelación.');
    }
} catch (Throwable $e) {
    setFlash('doctor_error', 'Error inesperado al enviar la petición.');
}

header('Location: ' . BASE_URL . '/views/doctor_citas.php');
exit;