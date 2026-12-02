<?php
require_once __DIR__ . '/../logic/config/config.php';
require_once __DIR__ . '/../logic/functions/sesion_functions.php';
require_once __DIR__ . '/../logic/middleware/rol_middleware.php';

requerirDoctor();

$usuario = obtenerUsuarioSesion();
$nombreDoctor = trim(($usuario['nombre'] ?? '') . ' ' . ($usuario['ape_paterno'] ?? ''));
?>
<div>
<nav class="sidebar locked">
  <div class="logo_items flex">
    <span class="nav_image">
      <img src="../assets/img/logo-blanco.png" alt="logo_img" />
    </span>
    <span class="logo_name"><?= htmlspecialchars(APP_NAME) ?></span>
    <i class="bx bx-lock-alt" id="lock-icon" title="Unlock Sidebar"></i>
    <i class="bx bx-x" id="sidebar-close"></i>
  </div>

  <div class="menu_container">
    <div class="menu_items">
      <ul class="menu_item">
        <div class="menu_title flex">
          <span class="title">Consulta Médica</span>
          <span class="line"></span>
        </div>
        <li class="item">
          <a href="doctor_dashboard.php" class="link flex">
            <i class='bx bx-home-alt'></i>
            <span>Panel Doctor</span>
          </a>
        </li>
        <li class="item">
          <a href="doctor_citas.php" class="link flex">
            <i class='bx bx-calendar-event'></i>
            <span>Mis Citas</span>
          </a>
        </li>
      </ul>

      <ul class="menu_item">
        <div class="menu_title flex">
          <span class="title">Cuenta y Jornada</span>
          <span class="line"></span>
        </div>
        <li class="item">
          <a href="doctor_perfil.php" class="link flex">
            <i class='bx bx-id-card'></i>
            <span>Perfil y Jornada</span>
          </a>
        </li>
      </ul>
    </div>

    <div class="sidebar_profile flex">
      <span class="nav_image">
        <img src="../assets/img/perfil.png" alt="logo_img" />
      </span>
      <div class="data_text">
        <span class="name">Dr(a). <?= htmlspecialchars($nombreDoctor) ?></span>
        <br>
        <span class="cerrar"><a href="../logic/controllers/cerrar_sesion.php">Cerrar sesion</a></span>
      </div>
    </div>
  </div>
</nav>

<nav class="navbar flex">
  <i class="bx bx-menu" id="sidebar-open"></i>
  <h1 class="search_box"><?= htmlspecialchars(APP_NAME) ?> — Doctor</h1>
  <span class="nav_image">
    <img src="../assets/img/logo-blanco.png" alt="logo_img" />
  </span>
</nav>
</div>
<br><br><br>