<?php

require_once __DIR__ . '/../config/config.php';
require_once __DIR__ . '/../functions/sesion_functions.php';
require_once __DIR__ . '/../middleware/rol_middleware.php';
require_once __DIR__ . '/../models/DoctorModel.php';

requerirDoctor();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    header('Location: ' . BASE_URL . '/views/doctor_perfil.php');
    exit;
}

$usuario   = obtenerUsuarioSesion();
$idDoctor  = (int) ($usuario['id_doctor'] ?? 0);
$idUsuario = (int) ($usuario['id_usuario'] ?? 0);

// Plantilla de lectura desde $_POST (solo campos editables permitidos)
$datos = [
    'telefono'     => trim((string) ($_POST['telefono'] ?? '')),
    'consultorio'  => trim((string) ($_POST['consultorio'] ?? '')),
    'hora_entrada' => trim((string) ($_POST['hora_entrada'] ?? '')),
    'hora_salida'  => trim((string) ($_POST['hora_salida'] ?? '')),
    'horario_lab'  => trim((string) ($_POST['horario_lab'] ?? '')),
];

if ($idDoctor <= 0 || $idUsuario <= 0 || $datos['consultorio'] === '' || $datos['hora_entrada'] === '' || $datos['hora_salida'] === '') {
    setFlash('doctor_error', 'Completa consultorio y horario de entrada/salida.');
    header('Location: ' . BASE_URL . '/views/doctor_perfil.php');
    exit;
}

try {
    $modelo = new DoctorModel();
    $modelo->actualizarPerfil($idDoctor, $idUsuario, $datos);
    setFlash('doctor_exito', 'Perfil y jornada laboral actualizados correctamente.');
} catch (PDOException $e) {
    $msg = $e->getMessage();
    if (preg_match('/\[SQL Server\](.+?)(?:\s*\(severity|\s*\[|$)/', $msg, $m)) {
        setFlash('doctor_error', trim($m[1]));
    } else {
        setFlash('doctor_error', 'No se pudo actualizar el perfil.');
    }
} catch (Throwable $e) {
    setFlash('doctor_error', 'Error inesperado al guardar los cambios.');
}

header('Location: ' . BASE_URL . '/views/doctor_perfil.php');
exit;