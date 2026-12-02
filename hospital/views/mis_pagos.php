<?php
require_once __DIR__ . '/../logic/middleware/rol_middleware.php';
require_once __DIR__ . '/../logic/models/PagoModel.php';

requerirPaciente();

$usuario    = obtenerUsuarioSesion();
$idPaciente = (int) ($usuario['id_paciente'] ?? 0);

$modelo     = new PagoModel();
$pendientes = $idPaciente > 0 ? $modelo->obtenerCitasPendientesPago($idPaciente) : [];
$historial  = $idPaciente > 0 ? $modelo->obtenerHistorialPagosPaciente($idPaciente) : [];

$errorFlash = getFlash('pago_error');
$exitoFlash = getFlash('pago_exito');
?>
<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Mis Pagos y Reembolsos - <?= htmlspecialchars(APP_NAME) ?></title>
    <link rel="stylesheet" href="../assets/css/MostrarP.css">
    <link rel="stylesheet" href="../assets/css/nav.css">
    <link href="https://unpkg.com/boxicons@2.1.4/css/boxicons.min.css" rel="stylesheet" />
    <script src="../assets/js/script.js" defer></script>
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/5.15.3/css/all.min.css">
    <link href="https://fonts.googleapis.com/css2?family=Roboto:wght@400;700&display=swap" rel="stylesheet">
</head>
<body class="MPbody">

<?php require_once __DIR__ . '/navbar_paciente.php'; ?>
<br><br>

    <main class="MPmain-content">
        <h1 class="MPh1">Pagos y Reembolsos de Citas</h1>

        <?php if ($errorFlash): ?>
            <div class="PG-alerta PG-error"><?= htmlspecialchars($errorFlash) ?></div>
        <?php endif; ?>

        <?php if ($exitoFlash): ?>
            <div class="PG-alerta PG-exito"><?= htmlspecialchars($exitoFlash) ?></div>
        <?php endif; ?>

        <section class="PG-seccion">
            <h2>Citas Pendientes de Prepago (Plazo de 8 horas)</h2>
            <div class="MPpersonal-list">
                <?php if (empty($pendientes)): ?>
                    <p>No tienes citas pendientes de pago.</p>
                <?php else: ?>
                    <?php foreach ($pendientes as $item):
                        $docNombre = trim($item['doctor_nombre'] . ' ' . $item['doctor_ape_paterno'] . ' ' . ($item['doctor_ape_materno'] ?? ''));
                        $fechaFmt  = htmlspecialchars((string) $item['fecha_cita']);
                        $horaFmt   = htmlspecialchars(substr((string) $item['hora_cita'], 0, 5));
                        $montoFmt  = number_format((float) $item['precio_cita'], 2);
                    ?>
                        <div class="MPpersonal-item">
                            <div class="MPpersonal-header" onclick="toggleInfo(this)">
                                <span class="personal-name">
                                    Cita #<?= (int) $item['id_cita'] ?> — <?= $fechaFmt ?> <?= $horaFmt ?> | Total: $<?= $montoFmt ?>
                                </span>
                                <i class="fas fa-chevron-down"></i>
                            </div>
                            <div class="MPpersonal-info">
                                <p><strong>Especialidad:</strong> <?= htmlspecialchars($item['nombre_especialidad']) ?></p>
                                <p><strong>Doctor:</strong> Dr(a). <?= htmlspecialchars($docNombre) ?> (Cons. <?= htmlspecialchars($item['consultorio']) ?>)</p>
                                <p><strong>Concepto:</strong> <?= htmlspecialchars($item['nombre_servicio']) ?></p>
                                <p><strong>Monto a pagar:</strong> $<?= $montoFmt ?></p>
                                <p><strong>Límite para pagar (8h):</strong> <?= htmlspecialchars((string) $item['limite_pago_prepago']) ?></p>

                                <form action="../logic/controllers/procesar_pago_cita.php" method="POST" onsubmit="return confirm('¿Confirmar el pago de $<?= $montoFmt ?> para la cita #<?= (int) $item['id_cita'] ?>?');">
                                    <input type="hidden" name="id_cita" value="<?= (int) $item['id_cita'] ?>">
                                    <button type="submit" class="MPsave-btn">Confirmar Pago ($<?= $montoFmt ?>)</button>
                                </form>
                            </div>
                        </div>
                    <?php endforeach; ?>
                <?php endif; ?>
            </div>
        </section>

        <section class="PG-seccion" style="margin-top: 28px;">
            <h2>Historial de Pagos y Reembolsos</h2>
            <div class="MPpersonal-list">
                <?php if (empty($historial)): ?>
                    <p>Aún no tienes pagos registrados.</p>
                <?php else: ?>
                    <?php foreach ($historial as $pago):
                        $docNombre = trim($pago['doctor_nombre'] . ' ' . $pago['doctor_ape_paterno'] . ' ' . ($pago['doctor_ape_materno'] ?? ''));
                        $montoFmt = number_format((float) $pago['monto'], 2);
                        $reembFmt = number_format((float) $pago['monto_reembolsado'], 2);
                    ?>
                        <div class="MPpersonal-item">
                            <div class="MPpersonal-header" onclick="toggleInfo(this)">
                                <span class="personal-name">
                                    Pago #<?= (int) $pago['id_pago'] ?> (Cita #<?= (int) $pago['id_cita'] ?>) — $<?= $montoFmt ?> [<?= htmlspecialchars($pago['estado_pago_registro']) ?>]
                                </span>
                                <i class="fas fa-chevron-down"></i>
                            </div>
                            <div class="MPpersonal-info">
                                <p><strong>Fecha de pago:</strong> <?= htmlspecialchars((string) $pago['fecha_pago']) ?></p>
                                <p><strong>Especialidad / Doctor:</strong> <?= htmlspecialchars($pago['nombre_especialidad']) ?> — Dr(a). <?= htmlspecialchars($docNombre) ?></p>
                                <p><strong>Fecha de la cita:</strong> <?= htmlspecialchars((string) $pago['fecha_cita']) ?> <?= htmlspecialchars(substr((string) $pago['hora_cita'], 0, 5)) ?></p>
                                <p><strong>Estado en tabla de pagos:</strong> <?= htmlspecialchars($pago['estado_pago_registro']) ?></p>
                                <p><strong>Estado de pago en cita:</strong> <?= htmlspecialchars($pago['estado_pago_cita']) ?></p>
                                <p><strong>Monto pagado:</strong> $<?= $montoFmt ?></p>
                                <?php if ((float) $pago['monto_reembolsado'] > 0): ?>
                                    <p><strong>Monto reembolsado:</strong> $<?= $reembFmt ?> (Fecha: <?= htmlspecialchars((string) $pago['fecha_reembolso']) ?>)</p>
                                <?php endif; ?>
                            </div>
                        </div>
                    <?php endforeach; ?>
                <?php endif; ?>
            </div>
        </section>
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
        .PG-alerta { padding: 12px 14px; border-radius: 6px; margin-bottom: 14px; font-weight: 500; }
        .PG-error { background: #fde8e8; color: #9b1c1c; border: 1px solid #f8b4b4; }
        .PG-exito { background: #def7ec; color: #03543f; border: 1px solid #84e1bc; }
    </style>
</body>
</html>