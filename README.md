# Deb4me

Debian 13 «trixie» liviana, x86_64, reproducible y configurable en texto plano.
Nace de congelar un escritorio i3 + zsh + micro + STK + `atajos` en una ISO
híbrida BIOS/UEFI y, a la vez, poder aplicarlo sobre una Debian ya instalada.

## Principios

- **Base Debian estable**, sin derivados, sin GNOME/KDE, sin Wayland, sin dconf.
- **Todo en archivos de texto**: `/etc`, `/etc/skel`, `~/.config`, `~/.zshrc`.
- **Selector de arranque** con 4 opciones claras: *Probar — Estándar liviano*,
  *Probar — Mínimo (equipos antiguos)*, *Instalar en el disco* y *Persistencia
  en USB*.
- **STK sin parchear** como gestor general, accesible vía wrapper y atajos de i3.
- **zsh sin Oh My Zsh**, con opciones *shell4me*, `compinit`, zoxide y **Starship**.
- **micro** como editor por defecto en todo el sistema.
- **Sesión propia `deb4me-session`** (LightDM `user-session=deb4me`): arranca i3 y abre la
  guía o el asistente según corresponda.
- **Instalador interactivo** (`deb4me-instalar`, entrada «Instalar Deb4me en el disco»):
  pregunta idioma, teclado, red/WiFi, perfil, disco, usuario y contraseña antes de
  instalar y deja el home del usuario listo (`~/STK`, `~/bin/atajos`, `~/bin/stk`,
  `~/ATAJOS.md`, `~/GUIA-DE-INICIO.md`).
- **Configuración guiada** (`deb4me-config-instalacion`) en el primer inicio del sistema
  instalado y con `Win + c`: idioma/teclado, red, STK, atajos+alias, gestor de archivos
  (Thunar, PCManFM o ranger), navegador (Firefox ESR o qutebrowser) y fondos de pantalla.
- **Fondos de pantalla** con el pack numerado Deb4me (`deb4me0_…`, `deb4me1.jpg`…) y
  selector `wp`/`wallpaper` con vista previa; permite añadir imágenes propias con
  `wp --add RUTA` y elegirlas junto al pack.
- **Guía de iniciación** (`bienvenida`) en el primer arranque de la ISO.
- **Navegador y gestor gráfico opcionales**: no se incluyen en el ISO; el instalador y la
  configuración guiada permiten instalar Firefox ESR o qutebrowser (`Win + b`) y Thunar o
  PCManFM (`Win + g`; si no hay ninguno, ranger).
- **Barra de estado**: base `i3bar + i3status` siempre disponible; el instalador permite
  elegir la mejora práctica con `i3blocks` (perfil, teclado, red, disco, hora) manteniendo
  `i3bar`, y `polybar` queda como extra visual opcional (`deb4me-extras`, barra superior
  complementaria con `i3bar` de respaldo).

## Estructura

```
build.sh                    Construye la ISO con live-build y genera SHA256SUMS
VERSION                     Versión de Deb4me
config/                     Overlays de live-build (paquetes, /etc, /etc/skel, hooks)
  package-lists/            Listas de paquetes de la ISO
  includes.chroot/          Archivos que se copian dentro del rootfs
  includes.binary/          Archivos de arranque (generados por el hook de binary)
  hooks/normal/             Hook que escribe los menús GRUB/Syslinux
perfiles/                   Fuente de verdad de la configuración
  common/                   Compartido por ambos perfiles
  estandar/                 Alacritty + PulseAudio + NetworkManager
  minimo/                   xterm + ALSA + nmcli (sin OpenGL)
herramientas/               atajos, bienvenida, deb4me-session, deb4me-config-instalacion,
                            deb4me-instalar, stk, replicar, ...
vendor/stk/                 Copia de STK (sin parchear) para builds reproducibles
docs/                       GUIA-DE-INICIO, ATAJOS, CONFIGURACION, ARQUITECTURA
tests/                      validar.sh (comprobaciones sin construir ISO), datos-sensibles.py,
                            instalar-hooks.sh y hooks/ (pre-commit y pre-push)
```

## Construir la ISO

En una Debian 13 con `sudo` y ~10 GB libres:

```sh
sudo apt update
sudo apt install live-build debootstrap xorriso squashfs-tools \
                 grub-efi-amd64-bin grub-pc-bin syslinux-common mtools dosfstools
sudo ./build.sh
```

El resultado queda en `../Deb4me-<versión>-amd64.iso` junto a `SHA256SUMS`.
Para validar la configuración sin construir la ISO:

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

```sh
sudo ./herramientas/replicar.sh --perfil estandar --usuario tu_usuario
```

## Documentación

- `docs/GUIA-DE-INICIO.md` — primeros 10 minutos.
- `docs/ATAJOS.md` — chuleta de atajos (fuente de datos de `atajos`).
- `docs/CONFIGURACION.md` — configuración del sistema y del gestor.
- `docs/ARQUITECTURA.md` — cómo se construye la ISO y cómo funcionan los perfiles.
