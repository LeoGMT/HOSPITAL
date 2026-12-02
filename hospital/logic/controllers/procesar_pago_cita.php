<?php

require_once __DIR__ . '/../config/config.php';
require_once __DIR__ . '/../functions/sesion_functions.php';
require_once __DIR__ . '/../middleware/rol_middleware.php';
require_once __DIR__ . '/../models/PagoModel.php';

requerirPaciente();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    header('Location: ' . BASE_URL . '/views/mis_pagos.php');
    exit;
}

$usuario    = obtenerUsuarioSesion();
$idPaciente = (int) ($usuario['id_paciente'] ?? 0);
$idUsuario  = (int) ($usuario['id_usuario'] ?? 0);
$idCita     = isset($_POST['id_cita']) ? (int) $_POST['id_cita'] : 0;

if ($idPaciente <= 0 || $idUsuario <= 0 || $idCita <= 0) {
    setFlash('pago_error', 'Datos de pago no válidos.');
    header('Location: ' . BASE_URL . '/views/mis_pagos.php');
    exit;
}

try {
    $modelo = new PagoModel();
    $res = $modelo->pagarCita($idCita, $idPaciente, $idUsuario);
    $montoFmt = number_format((float) ($res['monto_pagado'] ?? 0), 2);

    setFlash(
        'pago_exito',
        "Pago #{$res['id_pago_creado']} registrado por \${$montoFmt}. Tu cita #{$idCita} ahora está Confirmada y Pagada."
    );
    header('Location: ' . BASE_URL . '/views/mis_pagos.php');
    exit;
} catch (PDOException $e) {
    $mensaje = $e->getMessage();
    if (preg_match('/\[SQL Server\](.+?)(?:\s*\(severity|\s*\[|$)/', $mensaje, $match)) {
        setFlash('pago_error', trim($match[1]));
    } else {
        setFlash('pago_error', 'No se pudo procesar el pago de la cita.');
    }
    header('Location: ' . BASE_URL . '/views/mis_pagos.php');
    exit;
} catch (Throwable $e) {
    setFlash('pago_error', 'Error inesperado al registrar el pago.');
    header('Location: ' . BASE_URL . '/views/mis_pagos.php');
    exit;
}