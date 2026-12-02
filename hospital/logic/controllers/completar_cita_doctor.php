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
$idCita   = isset($_POST['id_cita']) ? (int) $_POST['id_cita'] : 0;

if ($idDoctor <= 0 || $idCita <= 0) {
    setFlash('doctor_error', 'Solicitud no válida para completar la cita.');
    header('Location: ' . BASE_URL . '/views/doctor_citas.php');
    exit;
}

try {
    $modelo = new DoctorModel();
    $modelo->completarCita($idCita, $idDoctor);
    setFlash('doctor_exito', "La cita #{$idCita} se marcó como Completada.");
} catch (PDOException $e) {
    $msg = $e->getMessage();
    if (preg_match('/\[SQL Server\](.+?)(?:\s*\(severity|\s*\[|$)/', $msg, $m)) {
        setFlash('doctor_error', trim($m[1]));
    } else {
        setFlash('doctor_error', 'No se pudo marcar la cita como completada.');
    }
} catch (Throwable $e) {
    setFlash('doctor_error', 'Error inesperado al completar la cita.');
}

header('Location: ' . BASE_URL . '/views/doctor_citas.php');
exit;