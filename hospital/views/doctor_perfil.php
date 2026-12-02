<?php
require_once __DIR__ . '/../logic/middleware/rol_middleware.php';
require_once __DIR__ . '/../logic/models/DoctorModel.php';

requerirDoctor();

$usuario   = obtenerUsuarioSesion();
$idUsuario = (int) ($usuario['id_usuario'] ?? 0);

$modelo = new DoctorModel();
$perfil = $idUsuario > 0 ? $modelo->obtenerPerfilPorUsuario($idUsuario) : null;

$errorFlash = getFlash('doctor_error');
$exitoFlash = getFlash('doctor_exito');
?>
<!DOCTYPE html>
<html lang="es">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Perfil del Doctor - <?= htmlspecialchars(APP_NAME) ?></title>
    <link rel="stylesheet" href="../assets/css/MostrarP.css">
    <link rel="stylesheet" href="../assets/css/nav.css">
    <link href="https://unpkg.com/boxicons@2.1.4/css/boxicons.min.css" rel="stylesheet" />
    <script src="../assets/js/script.js" defer></script>
    <link href="https://fonts.googleapis.com/css2?family=Roboto:wght@400;700&display=swap" rel="stylesheet">
</head>
<body class="MPbody">

<?php require_once __DIR__ . '/navbar_doctor.php'; ?>
<br><br>

    <main class="MPmain-content">
        <h1 class="MPh1">Mi Perfil y Jornada Laboral</h1>

        <?php if ($errorFlash): ?>
            <div class="DP-alerta DP-error"><?= htmlspecialchars($errorFlash) ?></div>
        <?php endif; ?>

        <?php if ($exitoFlash): ?>
            <div class="DP-alerta DP-exito"><?= htmlspecialchars($exitoFlash) ?></div>
        <?php endif; ?>

        <?php if ($perfil): ?>
            <div class="DP-card">
                <h3>Datos sensibles (solo lectura)</h3>
                <p><strong>Nombre:</strong> <?= htmlspecialchars($perfil['nombre'] . ' ' . $perfil['ape_paterno'] . ' ' . ($perfil['ape_materno'] ?? '')) ?></p>
                <p><strong>Número de empleado:</strong> <input type="text" readonly value="<?= htmlspecialchars((string) $perfil['num_empleado']) ?>"></p>
                <p><strong>Cédula profesional:</strong> <input type="text" readonly value="<?= htmlspecialchars((string) $perfil['cedula_profesional']) ?>"></p>
                <p><strong>Especialidad única:</strong> <input type="text" readonly value="<?= htmlspecialchars((string) $perfil['nombre_especialidad']) ?>"></p>

                <hr style="margin: 18px 0;">

                <h3>Datos editables y jornada de trabajo</h3>
                <form action="../logic/controllers/actualizar_perfil_doctor.php" method="POST">
                    <p>
                        <label><strong>Teléfono:</strong></label>
                        <input type="text" name="telefono" value="<?= htmlspecialchars((string) ($perfil['telefono'] ?? '')) ?>">
                    </p>
                    <p>
                        <label><strong>Consultorio:</strong></label>
                        <input type="text" name="consultorio" required value="<?= htmlspecialchars((string) $perfil['consultorio']) ?>">
                    </p>
                    <p>
                        <label><strong>Hora de entrada:</strong></label>
                        <input type="time" name="hora_entrada" required value="<?= htmlspecialchars(substr((string) $perfil['hora_entrada'], 0, 5)) ?>">
                    </p>
                    <p>
                        <label><strong>Hora de salida:</strong></label>
                        <input type="time" name="hora_salida" required value="<?= htmlspecialchars(substr((string) $perfil['hora_salida'], 0, 5)) ?>">
                    </p>
                    <p>
                        <label><strong>Etiqueta de horario:</strong></label>
                        <input type="text" name="horario_lab" value="<?= htmlspecialchars((string) ($perfil['horario_lab'] ?? '')) ?>">
                    </p>
                    <button type="submit" class="MPsave-btn">Guardar cambios</button>
                </form>
            </div>
        <?php else: ?>
            <p>No se encontró la información del doctor.</p>
        <?php endif; ?>
    </main>

    <style>
        .DP-card { background: #fff; padding: 20px; border-radius: 8px; box-shadow: 0 2px 8px rgba(0,0,0,0.08); }
        .DP-card input[readonly] { background: #f1f5f9; border: 1px solid #cbd5e1; padding: 6px 10px; border-radius: 5px; }
        .DP-card input[type="text"], .DP-card input[type="time"] { padding: 7px 10px; border: 1px solid #94a3b8; border-radius: 5px; margin-left: 6px; }
        .DP-alerta { padding: 12px 14px; border-radius: 6px; margin-bottom: 14px; font-weight: 500; }
        .DP-error { background: #fde8e8; color: #9b1c1c; border: 1px solid #f8b4b4; }
        .DP-exito { background: #def7ec; color: #03543f; border: 1px solid #84e1bc; }
    </style>
</body>
</html>