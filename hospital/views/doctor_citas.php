<?php
require_once __DIR__ . '/../logic/middleware/rol_middleware.php';
require_once __DIR__ . '/../logic/models/DoctorModel.php';

requerirDoctor();

$usuario  = obtenerUsuarioSesion();
$idDoctor = (int) ($usuario['id_doctor'] ?? 0);

$modelo = new DoctorModel();
$citas  = $idDoctor > 0 ? $modelo->obtenerCitasDoctor($idDoctor) : [];

$errorFlash = getFlash('doctor_error');
$exitoFlash = getFlash('doctor_exito');
?>
<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Citas del Doctor - <?= htmlspecialchars(APP_NAME) ?></title>
    <link rel="stylesheet" href="../assets/css/MostrarP.css">
    <link rel="stylesheet" href="../assets/css/nav.css">
    <link href="https://unpkg.com/boxicons@2.1.4/css/boxicons.min.css" rel="stylesheet" />
    <script src="../assets/js/script.js" defer></script>
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/5.15.3/css/all.min.css">
    <link href="https://fonts.googleapis.com/css2?family=Roboto:wght@400;700&display=swap" rel="stylesheet">
</head>
<body class="MPbody">

<?php require_once __DIR__ . '/navbar_doctor.php'; ?>
<br><br>

    <main class="MPmain-content">
        <h1 class="MPh1">Agenda de Citas Médicas</h1>

        <?php if ($errorFlash): ?>
            <div class="DC-alerta DC-error"><?= htmlspecialchars($errorFlash) ?></div>
        <?php endif; ?>

        <?php if ($exitoFlash): ?>
            <div class="DC-alerta DC-exito"><?= htmlspecialchars($exitoFlash) ?></div>
        <?php endif; ?>

        <div class="MPpersonal-list">
            <?php if (empty($citas)): ?>
                <p>No tienes citas asignadas por el momento.</p>
            <?php else: ?>
                <?php foreach ($citas as $cita):
                    $pacNombre = trim($cita['paciente_nombre'] . ' ' . $cita['paciente_ape_paterno'] . ' ' . ($cita['paciente_ape_materno'] ?? ''));
                    $horaInicio = substr((string) $cita['hora_cita'], 0, 5);
                    $horaFin    = substr((string) $cita['hora_fin_cita'], 11, 5);
                    $esActiva   = in_array($cita['estado'], ['Programada', 'Confirmada'], true);
                    $enVentana  = ((int) ($cita['puede_completar_ahora'] ?? 0)) === 1 && $esActiva;
                    $solPendiente = (($cita['estado_solicitud_cancelacion'] ?? '') === 'Pendiente');
                ?>
                    <div class="MPpersonal-item">
                        <div class="MPpersonal-header" onclick="toggleInfo(this)">
                            <span class="personal-name">
                                <?= htmlspecialchars((string) $cita['fecha_cita']) ?> (<?= $horaInicio ?> - <?= $horaFin ?>) —
                                <?= htmlspecialchars($pacNombre) ?> [<?= htmlspecialchars($cita['estado']) ?>]
                            </span>
                            <i class="fas fa-chevron-down"></i>
                        </div>
                        <div class="MPpersonal-info">
                            <p><strong>Paciente:</strong> <?= htmlspecialchars($pacNombre) ?> (Sexo: <?= htmlspecialchars((string) ($cita['sexo'] ?? 'N/A')) ?>, Tipo sangre: <?= htmlspecialchars((string) ($cita['tipo_sangre'] ?? 'N/A')) ?>)</p>
                            <p><strong>Teléfono paciente:</strong> <?= htmlspecialchars((string) ($cita['paciente_telefono'] ?? 'N/A')) ?></p>
                            <p><strong>Concepto:</strong> <?= htmlspecialchars($cita['concepto_cita']) ?> ($<?= number_format((float) $cita['monto_consulta'], 2) ?>)</p>
                            <p><strong>Estado de la cita:</strong> <strong><?= htmlspecialchars($cita['estado']) ?></strong> | <strong>Pago:</strong> <?= htmlspecialchars($cita['estado_pago']) ?></p>
                            <p><strong>Motivo de consulta:</strong> <?= htmlspecialchars((string) ($cita['motivo_consulta'] ?? 'No especificado')) ?></p>

                            <?php if (!empty($cita['estado_solicitud_cancelacion'])): ?>
                                <p>
                                    <strong>Solicitud de cancelación:</strong> <?= htmlspecialchars($cita['estado_solicitud_cancelacion']) ?>
                                    <?php if (!empty($cita['motivo_cancelacion'])): ?>
                                        — Motivo: <?= htmlspecialchars($cita['motivo_cancelacion']) ?>
                                    <?php endif; ?>
                                    <?php if (!empty($cita['observacion_recepcion'])): ?>
                                        (Recepción: <?= htmlspecialchars($cita['observacion_recepcion']) ?>)
                                    <?php endif; ?>
                                </p>
                            <?php endif; ?>

                            <?php if ($esActiva): ?>
                                <div class="DC-acciones">
                                    <!-- Botón 1: Marcar como completada (solo dentro de la media hora de la cita) -->
                                    <form action="../logic/controllers/completar_cita_doctor.php" method="POST" style="display:inline;">
                                        <input type="hidden" name="id_cita" value="<?= (int) $cita['id_cita'] ?>">
                                        <button type="submit" class="MPsave-btn" <?= $enVentana ? '' : 'disabled title="Solo disponible durante la ventana de 30 minutos de la cita"' ?>>
                                            Marcar como completada
                                        </button>
                                    </form>

                                    <!-- Botón 2: Petición de cancelación (disponible en cualquier momento mientras esté activa) -->
                                    <?php if (!$solPendiente): ?>
                                        <form action="../logic/controllers/solicitar_cancelacion_doctor.php" method="POST" class="DC-form-cancela">
                                            <input type="hidden" name="id_cita" value="<?= (int) $cita['id_cita'] ?>">
                                            <input type="text" name="motivo_cancelacion" required maxlength="255" placeholder="Motivo de petición de cancelación...">
                                            <button type="submit" class="MPdelete-btn">Solicitar cancelación</button>
                                        </form>
                                    <?php else: ?>
                                        <span class="DC-badge-pendiente">Petición de cancelación enviada (esperando recepcionista)</span>
                                    <?php endif; ?>
                                </div>
                            <?php endif; ?>
                        </div>
                    </div>
                <?php endforeach; ?>
            <?php endif; ?>
        </div>
    </main>

    <script>
        function toggleInfo(element) {
            const info = element.nextElementSibling;
            info.style.display = info.style.display === 'block' ? 'none' : 'block';
            const icono = element.querySelector('i');
            if (icono) {
                icono.classList.toggle('fa-chevron-down');
                icono.classList.toggle('fa-chevron-up');
            }
        }
    </script>

    <style>
        .MPpersonal-info { display: none; }
        .DC-alerta { padding: 12px 14px; border-radius: 6px; margin-bottom: 14px; font-weight: 500; }
        .DC-error { background: #fde8e8; color: #9b1c1c; border: 1px solid #f8b4b4; }
        .DC-exito { background: #def7ec; color: #03543f; border: 1px solid #84e1bc; }
        .DC-acciones { margin-top: 12px; display: flex; flex-wrap: wrap; gap: 10px; align-items: center; }
        .DC-form-cancela { display: inline-flex; flex-wrap: wrap; gap: 8px; align-items: center; }
        .DC-form-cancela input { padding: 7px 10px; border: 1px solid #cbd5e1; border-radius: 5px; }
        .DC-badge-pendiente { background: #fef3c7; color: #92400e; padding: 6px 10px; border-radius: 5px; font-size: 0.88rem; }
        button:disabled { opacity: 0.5; cursor: not-allowed; }
    </style>
</body>
</html>