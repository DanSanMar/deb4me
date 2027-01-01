# Deb4me

Debian 13 «trixie» liviana, x86_64, reproducible y configurable en texto plano.
Nace de congelar un escritorio i3 + zsh + micro + STK + `atajos` en una ISO
híbrida BIOS/UEFI y, a la vez, poder aplicarlo sobre una Debian ya instalada.

## Idea principal

**Una personalización básica sobre Debian que sea siempre tu sistema personal, tanto en un equipo antiguo de bajos recursos como en uno moderno.** Deb4me no busca imponer un escritorio pesado ni decenas de programas distintos: parte de una Debian 13 limpia, le pone una base sencilla y coherente (i3 + zsh + micro + ranger + tmux + fzf + STK) y la deja lista para que la adaptes a tus manos una vez y la repitas en todos tus equipos.

Se apoya en tres ideas:

### 1. De equipos antiguos a modernos, sin cambiar de sistema

La misma ISO incluye dos perfiles elegibles en el menú de arranque y cambiables después con `deb4me-perfil` (también desde el menú `stk`):

- **`minimo` (equipos antiguos / bajos recursos):** `xterm` en lugar de Alacritty, sonido con ALSA (sin PulseAudio), red gestionada con `nmcli` y **sin OpenGL**. Menos carga y máxima compatibilidad en hardware modesto o antiguo.
- **`estandar` (uso general / equipos modernos):** terminal `Alacritty`, PulseAudio y NetworkManager, manteniendo una base liviana sin GNOME ni KDE.

En ambos perfiles el gestor de ventanas, los atajos, la terminal (`zsh`), el editor (`micro`) y las herramientas son **los mismos**: lo que cambia es cuánto pide al hardware, no lo que tienes que aprender ni recordar. Puedes arrancar cualquiera en vivo desde un USB (o USB con persistencia) y probarlo sin tocar el disco.

### 2. Atajos y multifunción simple

La idea es hacer mucho con **pocas herramientas conocidas y bien conectadas**, usando el teclado (`Win` como modificador y disposición pensada para teclado en español: `j / k / l / ñ`):

- **Un flujo común con el teclado:** i3 mueve, divide y organiza ventanas (`Win + Enter` terminal, `Win + q` cerrar, `Win + 1…0` escritorios); `zsh` con alias cortos y opciones *shell4me* resuelve la línea de comandos; `micro` edita cualquier texto sin salir de ella; `ranger` (`Win + a`) gestiona archivos con teclas; `tmux` convierte una sola terminal en varias sesiones de trabajo.
- **Menús `fzf` en lugar de paneles complejos:** la misma interfaz sencilla (buscar + previsualizar) se reutiliza para `atajos`, `wp` (fondos de pantalla), `deb4me-perfil` y `STK`. Firefox ESR viene incluido en la ISO (`Win + b`); `qutebrowser` y el gestor gráfico de archivos (Thunar o PCManFM, con `ranger` como comodín) son opcionales.
- **Multifunción de verdad:** `STK` (vía el wrapper `stk`) reúne en menús tanto el entorno Deb4me (atajos, guías, bienvenida, cambio de perfil) como la administración y el mantenimiento del sistema. Y **`atajos` no es solo una chuleta**: sirve a la vez para **buscar** atajos, **ver/editar** el archivo de configuración de cada tecla, **copiarlo**, **ejecutar** directamente las acciones que tengan asignadas y **añadir atajos propios** (`atajos --add "tecla|acción"` o `~/.config/atajos/custom.md`). Para empezar basta con los 12 atajos más usados que encabezan `ATAJOS.md`.

### 3. Pensada para replicar un sistema personal

Tu sistema no depende de ajustes manuales que se olvidan: vive en **archivos de texto versionables** dentro de este repositorio (`perfiles/` para el sistema y el home, `herramientas/` para los scripts y `docs/` para tus chuletas):

- **Tu configuración común en un sitio, los matices del hardware aparte:** lo personal (alias de zsh, atajos de i3, `micro`, fondos, scripts en `~/bin`) va en `perfiles/common/`; solo lo que cambia según el equipo va en `perfiles/minimo/` o `perfiles/estandar/`. Ajustas en `common` y todos los perfiles heredan tu personalización.
- **Dos formas de llevarlo a un equipo:**
  1. **USB en vivo o con persistencia:** arrancas el PC, pruebas *Estándar* o *Mínimo* y decides sin instalar.
  2. **Replicar sobre una Debian 13 ya instalada (opcional):** `replicar.sh` aplica el perfil **sin formatear ni tocar particiones, Samba, GRUB ni el shell del usuario**, con simulación `--dry-run` previa y copia de seguridad automática de lo que sobrescribe en `/var/backups/deb4me-<fecha>/`. No instala `live-boot`/`live-config` ni servicios de la ISO.
- **Tuyo y seguro de subir a tu repo:** al ser texto plano en git, puedes mantener tu propia rama o fork con tus alias, atajos y scripts. Para evitar publicar por descuido contraseñas o datos personales al hacer `push`, incluye un escáner y hooks de git que lo bloquean antes de salir (ver más abajo).

## Principios

- **Base Debian estable**, sin derivados, sin GNOME/KDE, sin Wayland, sin dconf.
- **Todo en archivos de texto**: `/etc`, `/etc/skel`, `~/.config`, `~/.zshrc`.
- **Selector de arranque live** con 4 opciones claras: *Probar — Mínimo (equipos antiguos, por defecto)*,
  *Probar — Estándar liviano*, *Modo seguro (nomodeset, perfil mínimo)* y *Persistencia en USB*.
  Sin instalador al disco: la ISO es para probar/usar en vivo.
- **STK sin parchear** como gestor general, accesible vía wrapper y atajos de i3.
- **zsh sin Oh My Zsh**, con opciones *shell4me*, `compinit`, zoxide y **Starship**.
- **micro** como editor por defecto en todo el sistema.
- **Sesión propia `deb4me-session`** (LightDM `user-session=deb4me`): arranca i3 y abre la
  guía de bienvenida en el primer arranque live.
- **Configuración guiada** (`deb4me-config-instalacion`, `Win + c`): idioma/teclado, red,
  atajos, gestor de archivos (Thunar, PCManFM o ranger), navegador y fondos de pantalla.
  En live los cambios se conservan solo con persistencia USB. Usuario live `deb4me` y contraseña inicial `deb4me` (se muestra en el menú de arranque y la bienvenida; cámbiala con `passwd`).
- **WiFi real desde la ISO**: firmware de las tarjetas más comunes en `non-free-firmware`
  (Intel, Realtek, Atheros, Broadcom, MediaTek, Marvell/Libertas, TI) y asistente
  `deb4me-wifi` con diagnóstico de `rfkill`, driver, firmware y conexión guiada
  (también `nmcli`/`nmtui`). Guía completa en `docs/WIFI.md` (`~/WIFI.md`).
- **Navegador incluido**: `firefox-esr` viene en la ISO (`Win + b`).
- **Fondos de pantalla** con el pack numerado Deb4me (`deb4me0_…`, `deb4me1.jpg`…) y
  selector `wp`/`wallpaper` con vista previa; permite añadir imágenes propias con
  `wp --add RUTA` y elegirlas junto al pack.
- **Guía de iniciación** (`bienvenida`) en el primer arranque de la ISO.
- **Persistencia USB guiada**: `deb4me-persistencia` diagnostica por qué falló la persistencia y prepara un USB (partición ext4 `persistence` + `persistence.conf` con `/ union`) sin borrar la ISO si hay espacio libre; disponible desde la bienvenida y desde el aviso de sesión.
- **Barra de estado**: base `i3bar + i3status` siempre disponible; `i3blocks` y `polybar`
  quedan como extras opcionales instalables con conexión a Internet.

## Estructura

```
build.sh                    Construye la ISO con live-build, genera .sha256 y la audita
VERSION                     Versión de Deb4me
config/                     Overlays de live-build (paquetes, /etc, /etc/skel, hooks)
  package-lists/            Listas de paquetes de la ISO
  includes.chroot/          Archivos que se copian dentro del rootfs
  includes.binary/          Archivos de arranque (generados por el hook de binary)
  hooks/normal/             Hook que escribe los menús GRUB/Syslinux
paquetes-sistema/           Listas de paquetes sin live-* para replicar.sh --paquetes
perfiles/                   Fuente de verdad de la configuración
  common/                   Compartido por ambos perfiles
  estandar/                 Alacritty + PulseAudio + NetworkManager
  minimo/                   xterm + ALSA + nmcli (sin OpenGL)
herramientas/               atajos, bienvenida, deb4me-session, deb4me-config-instalacion,
                            deb4me-wifi, deb4me-persistencia, stk, replicar, wallpaper, ...
vendor/stk/                 Copia de STK v7.2.5 (sin parchear) para builds reproducibles
docs/                       GUIA-DE-INICIO, WIFI, ATAJOS, CONFIGURACION, ARQUITECTURA
tests/                      validar.sh (comprobaciones sin construir ISO), revisar-iso.sh,
                            datos-sensibles.py, instalar-hooks.sh y hooks/ (pre-commit y pre-push)
```

## Construir la ISO

En una Debian 13 con `sudo` y ~10 GB libres:

```sh
sudo apt update
sudo apt install live-build debootstrap xorriso squashfs-tools \
                 grub-efi-amd64-bin grub-pc-bin syslinux-common mtools dosfstools
sudo ./build.sh
```

`build.sh` configura el área `non-free-firmware` de Debian 13 para incluir el
firmware WiFi en la ISO. El resultado queda en `../Deb4me-<versión>-amd64.iso`
junto a `Deb4me-<versión>-amd64.iso.sha256` (se audita automáticamente con
`tests/revisar-iso.sh`). Para validar la configuración sin construir la ISO:

```sh
./tests/validar.sh
```

`validar.sh` incluye además un escáner de datos sensibles (`tests/datos-sensibles.py`) que revisa
que no haya contraseñas literales, claves privadas, tokens, emails ni datos personales del equipo
en los archivos del repositorio.

Para que además **bloquee** automáticamente los `git commit` y `git push` con datos sensibles:

```sh
./tests/instalar-hooks.sh            # activa los hooks en este clon (core.hooksPath=tests/hooks)
./tests/instalar-hooks.sh --estado   # consulta si están activos
./tests/instalar-hooks.sh --desactivar
```

- Hay que ejecutarlo una vez en cada `git clone` (git no copia hooks ni config al clonar).
- Excepciones o términos personales extra (apellidos, familia, clientes…): archivo local
  `tests/.datos-sensibles.local` (en `.gitignore`, nunca se sube), una entrada por línea;
  `texto` lo prohíbe y `!texto` ignora las líneas que contengan `texto`. También valen las
  variables de entorno `DEB4ME_DATOS_SENSIBLES` y `DEB4ME_PERMITIR_DATOS` (separadas por `:`).
- Los nombres de usuario, hostname y `git config user.email` del equipo se leen en tiempo de
  ejecución y **no** están escritos en ningún archivo versionado.
- `pre-push` revisa todos los commits que se van a subir, no solo `HEAD`: un secreto añadido
  en un commit intermedio y borrado después tampoco llega a GitHub.
- Las claves privadas y tokens conocidos también se buscan dentro de archivos binarios (p. ej. imágenes).
- Si un hook bloquea algo que quieres subir a sabiendas: `git commit --no-verify` / `git push --no-verify`.
- Nota: esto protege el **contenido** de los archivos. El nombre/email de autor de cada commit
  (cabecera de git) se gestiona con `git config user.name` y `git config user.email`.

## Aplicar sobre una Debian ya instalada

Para replicar este sistema personal sobre otra Debian 13 existente sin formatear ni tocar particiones:

```sh
# 1. Simulación primero (no escribe nada)
sudo ./herramientas/replicar.sh --perfil estandar --usuario tu_usuario --dry-run

# 2. Aplicar (respalda antes lo que sobrescribe en /var/backups/deb4me-<fecha>/)
sudo ./herramientas/replicar.sh --perfil estandar --usuario tu_usuario
```

En un sistema donde Deb4me ya está instalado, el mismo script está disponible como `deb4me-replicar`. Para equipos antiguos usa `--perfil minimo` (o `deb4me-perfil` desde la sesión para cambiar entre ambos).

## Documentación

- `docs/GUIA-DE-INICIO.md` — primeros 10 minutos.
- `docs/WIFI.md` — diagnóstico WiFi en PC real, firmware, `rfkill` y conexión.
- `docs/ATAJOS.md` — chuleta de atajos (fuente de datos de `atajos`).
- `docs/CONFIGURACION.md` — configuración del sistema y del gestor.
- `docs/ARQUITECTURA.md` — cómo se construye la ISO y cómo funcionan los perfiles.
