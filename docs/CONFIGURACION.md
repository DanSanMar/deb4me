# Deb4me — Configuración del sistema

Este documento describe los archivos de texto que definen Deb4me y el comportamiento de sus herramientas. No hay GNOME, KDE, dconf ni Oh My Zsh: todo se ajusta en `/etc`, `/etc/skel` y `~/.config`.

## 1. Fuentes de verdad

| Ubicación en el repositorio | Destino en el sistema | Contenido |
|---|---|---|
| `perfiles/common/etc/skel/` | `/etc/skel/` y `~/` | `.zshrc`, `.zprofile`, `.profile`, `.xsession`, `ATAJOS.md`, `.config/*` |
| `perfiles/common/etc/i3status.conf` | `/etc/i3status.conf` | Barra base i3bar + i3status |
| `perfiles/common/etc/skel/.config/i3blocks/config` | `~/.config/i3blocks/config` | Módulos de la barra mejorada i3blocks |
| `perfiles/common/etc/skel/.config/polybar/config.ini` | `~/.config/polybar/config.ini` | Barra superior opcional polybar |
| `perfiles/common/etc/skel/.config/deb4me/barra` | `~/.config/deb4me/barra` | Preferencia de barra: base/i3blocks/polybar |
| `perfiles/common/etc/default/keyboard` | `/etc/default/keyboard` | Teclado `es`, modelo `pc105` |
| `perfiles/common/etc/lightdm/lightdm.conf` | `/etc/lightdm/lightdm.conf` | Autologin `deb4me`, sesión `deb4me`, lista de usuarios visible si falla el autologin (solo ISO/rootfs) |
| `perfiles/common/usr/share/xsessions/deb4me.desktop` | `/usr/share/xsessions/deb4me.desktop` | Sesión LightDM `deb4me` → `deb4me-session` |
| `config/includes.chroot/etc/sudoers.d/deb4me` | `/etc/sudoers.d/deb4me` | `sudo` NOPASSWD para `deb4me` (solo ISO live) |
| `perfiles/estandar/etc/skel/.config/` | `/etc/skel/.config/` | `i3/config`, `alacritty.toml` |
| `perfiles/minimo/etc/skel/.config/` | `/etc/skel/.config/` | `i3/config` |
| `perfiles/*/etc/deb4me/env` | `/etc/deb4me/profile` | `DEB4ME_PROFILE` y `TERMINAL` |
| `docs/ATAJOS.md` | `~/ATAJOS.md` y `/usr/local/share/doc/deb4me/ATAJOS.md` | Chuleta y fuente de datos de `atajos` |
| `docs/WIFI.md` | `~/WIFI.md` y `/usr/local/share/doc/deb4me/WIFI.md` | Guía de WiFi: firmware, rfkill, diagnóstico y conexión |
| `perfiles/common/etc/skel/Imágenes/wallpapers/` | `/etc/skel/Imágenes/wallpapers/` y `~/Imágenes/wallpapers/` | Pack numerado de fondos Deb4me (`deb4me0_…`, `deb4me1.jpg`…) y espacio para imágenes propias |
| `herramientas/*` | `/usr/local/bin/*` y `/etc/skel/bin/{atajos,stk,deb4me-config-instalacion}` | Scripts ejecutables y accesos visibles en el home (`atajos` es un enlace a `/usr/local/bin/atajos`) |
| `docs/GUIA-DE-INICIO.md` | `/etc/skel/GUIA-DE-INICIO.md` (`~/GUIA-DE-INICIO.md`) | Guía visible en el home del usuario |
| `docs/WIFI.md` | `/etc/skel/WIFI.md` (`~/WIFI.md`) | Guía de WiFi visible en el home del usuario |
| `vendor/stk/` | `/usr/local/share/deb4me/stk` | STK v7.2.5 sin parchear |

## 2. Perfiles

| | Estándar liviano | Mínimo |
|---|---|---|
| Terminal | `alacritty` (`TERMINAL=alacritty`) | `xterm` (`TERMINAL=xterm`) |
| Audio | PulseAudio (`pactl`) | ALSA (`amixer`) |
| Red | NetworkManager (`nmcli`/`nmtui`, sin applet) | `nmcli`/`nmtui` |
| RAM en reposo | ~250–350 MB | ~180–250 MB |

Ambos perfiles están presentes en el ISO: la elección en el arranque (`deb4me.profile=`) solo cambia la configuración aplicada, no los paquetes instalados. `deb4me-perfil` permite cambiar después en caliente.

## 3. i3

- `Mod4` = tecla Windows. Teclado español: la tecla de la derecha es `ñ`.
- Patrón de movimiento girado: `j` = izquierda, `k` = abajo, `l` = arriba, `ñ` = derecha (no Vim).
- Espacios de trabajo: `1: Base`, `2`, `3`, `4`, `5: Inco`, `6`…`10`.
- Barra: `/etc/i3status.conf` (i3 4.24, sin `gaps`); `i3bar` usa `deb4me-barra status`, que elige i3status o i3blocks según `~/.config/deb4me/barra` y cae a i3status si falta algo. Con `polybar`, `deb4me-barra auto` lanza la barra superior complementaria.
- `Win+Shift+p` añade a la vista de sistema: `[a] atajos`, `[g] guías`, `[w] bienvenida`, `[f]ondo`, `[n] deb4me-wifi` y STK; `Win+Shift+w` abre directamente el gestor de fondos.
- No se lanzan `nm-applet` ni `dex` al inicio.

## 4. zsh y Starship

Bloque *shell4me*: `autocd`, `correct`, `correctall`, `histignoredups`, `histfindnodups`, `sharehistory`, `bgnice`, `nonomatch`; `unsetopt globdots`, `unsetopt extendedglob`.

Autocompletado: `compinit` con `matcher-list 'm:{a-z}={A-Za-z}'` y `menu select`. Historial: 50 000 entradas en `~/.zsh_history`. Incluye `zoxide`, alias de tmux (`t`, `ta`, `tn`, `tl`, `tk`), `eza`/`bat` cuando están disponibles y `reload`.

Prompt: **Starship** con `eval "$(starship init zsh)"`, configurado en `~/.config/starship.toml` (símbolos DejaVu, sin Nerd Font obligatoria).

## 5. Herramientas

### `atajos`
Gestor interactivo de atajos con fzf. Fuente: `ATAJOS.md` + `~/.config/atajos/custom.md` (personalizaciones del usuario, nunca sobrescritas).

- **Un solo binario canónico:** `/usr/local/bin/atajos` (copia de `herramientas/atajos`). `~/bin/atajos` y `/etc/skel/bin/atajos` son **enlaces simbólicos** a él; no hay copias duplicadas ni alias `atajos` en `.zshrc`/`.bashrc` (se eliminan los antiguos al reconfigurar).
- Si falta `~/ATAJOS.md`, cae al respaldo del sistema (`/usr/local/share/doc/deb4me/ATAJOS.md`, `/etc/skel/ATAJOS.md`).
- Los temporales se crean en `${TMPDIR:-/tmp}` con caída segura a `/tmp` (no depende de `/tmp/opencode` ni de rutas del host); se limpian al salir.
- Los atajos se resaltan en **negrita amarillo brillante** (`\033[1;93m` … `\033[0m`) en la lista principal, la vista previa y los submenús.
- `unset NO_COLOR` y `FZF_COLORES=...fg+:-1:bold,bg+:236,hl:-1:underline,hl+:-1:bold:underline` conservan el color en la fila seleccionada; el puntero verde y el fondo gris suave indican la selección.
- «▶ Ejecutar acción» va primero y «Copiar al portapapeles» al final; las acciones destructivas piden confirmación.
- `atajos --list` imprime texto sin ANSI para `grep` y scripts.

### `deb4me-wifi`
Diagnóstico y conexión WiFi sin `nm-applet`. `--estado` resume NetworkManager, radio WiFi, `rfkill` e interfaces; `--diagnostico` muestra `rfkill`, `iw`, interfaces, hardware (`lspci`/`lsusb`), módulos, firmware visible y mensajes de `dmesg`/`journalctl`; `--activar` desbloquea `rfkill` y enciende NetworkManager/radio; `--listar` enumera redes; `--conectar [SSID]` conecta con contraseña oculta, admite red oculta y verifica Internet. Sin opciones abre el asistente (conectar, diagnóstico, activar, nmtui). El parser de `nmcli -t` respeta escapes y SSID con `:`, espacios o acentos, y el selector `fzf` entrega el SSID exacto a `nmcli`. No registra contraseñas en logs. La ISO incluye los firmware WiFi del área `non-free-firmware` y las herramientas `rfkill`, `iw`, `pciutils` y `usbutils`. Guía completa: `docs/WIFI.md`.

### `wallpaper`
Gestor de fondo de pantalla con fzf y vista previa ANSI (sin dependencias extra):

- Carpeta por defecto: `~/Imágenes/wallpapers` (admite `--dir RUTA` o `WALL_DIR`). Formatos: jpg/jpeg/png/webp/svg/bmp/gif.
- El pack de fondos está incluido en la ISO en `perfiles/common/etc/skel/Imágenes/wallpapers/`: pasa por `/etc/skel` al home del usuario live (`deb4me`) y al de un usuario de Debian donde se replique, con propietario correcto. Incluye los fondos numerados `deb4me0_debian_crimson_fold.jpg` y `deb4me1.jpg`…`deb4me5.jpg`.
- `wallpaper` abre el selector con fzf y vista previa; `wp` es su alias en zsh/bash. `wallpaper --set ARCHIVO` aplica uno directo; `wallpaper --restore` reaplica el último; `--list` muestra los fondos disponibles; `--mode fill|stretch|center` (también `WALLPAPER_MODE`) controla el escalado y se guarda junto a la elección.
- **Imágenes propias**: `wp --add RUTA` acepta un archivo o una carpeta, copia las imágenes compatibles a `~/Imágenes/wallpapers` sin sobrescribir (si repite nombre usa `_2`, `_3`…) y las deja disponibles en el mismo selector `wp`, mezcladas con el pack Deb4me. El paso **7. Fondos de pantalla** de `deb4me-config-instalacion` permite elegir, añadir imágenes propias (indicando ruta), listar y reaplicar el último fondo.
- No hay fondo por defecto prefijado: hasta la primera elección `wallpaper --restore` no hace nada. Al elegir, guarda la ruta en `~/.config/wallpaper/actual`, el modo en `~/.config/wallpaper/modo` y `i3` lo restaura al iniciar sesión (`exec --no-startup-id wallpaper --restore`).
- Usa `feh`, `xwallpaper` o `nitrogen` si están instalados (respetando el modo fill/stretch/center); si no, aplica el pixmap sobre la raíz X11 mediante `GdkPixbuf + libX11` con `ctypes` (funciona en Debian 13 sin `sudo` ni paquetes adicionales).
- Para la vista previa usa `chafa` si existe; si no, genera miniaturas truecolor en terminal con `GdkPixbuf`.
- Atajos: alias de terminal `wp` (`alias wp="wallpaper"` en `~/.zshrc` y en `.bashrc` tras el configurador), `Win+Shift+w` y `Win+Shift+p` → `[f]ondo`; también aparece como atajo ejecutable `wallpaper` en `atajos`.

### `bienvenida`
Guía de iniciación con fzf en la ISO viva; se abre en cada arranque hasta marcar «No volver a mostrar» (`~/.config/bienvenida/visto`). Muestra el usuario `deb4me` y la contraseña inicial `deb4me` (cambiable con `passwd`) y el estado de la persistencia. Su opción **4. Red y WiFi** abre `deb4me-wifi` y la **9. Persistencia USB** abre `sudo deb4me-persistencia`. Reabrir con `bienvenida --force`.

### `deb4me-persistencia`
Diagnóstico y preparación de la persistencia USB. Sin opciones muestra el estado, los requisitos y un asistente para preparar un USB; `--estado` solo diagnostica (cmdline, `/proc/mounts`, particiones `persistence`, `persistence.conf`), `--listar` enumera los USB y su espacio libre y `--preparar [DISCO]` prepara uno con confirmación. Con espacio libre añade una partición ext4 etiquetada `persistence` y `persistence.conf` (`/ union`) sin borrar lo existente, incluso en el USB de arranque (se activa al reiniciar); sin espacio libre solo borra un USB que no sea el de arranque tras escribir `BORRAR`. Verifica la tabla escrita, que el kernel reconozca la partición con el tamaño esperado, ext4, la etiqueta y `persistence.conf` antes de informar de éxito. `--manual [DISCO]` muestra instrucciones y comandos manuales paso a paso para hacerlo desde una terminal en modo live. Usa `sfdisk`, `mkfs.ext4`, `partx`, `blockdev` y utilidades ya presentes en la ISO (sin `parted`).

### `deb4me-session` y `deb4me.desktop`
LightDM usa `user-session=deb4me`, que ejecuta `/usr/local/bin/deb4me-session` (no `~/.xsession`, que LightDM ignora). La sesión carga `/etc/deb4me/profile`, arranca i3 y lanza en una terminal:
- En la ISO viva: `bienvenida` mientras no exista `~/.config/bienvenida/visto`; si la persistencia estaba pedida pero falló, muestra primero un aviso que permite abrir `sudo deb4me-persistencia` con Enter. La opción 4 de la bienvenida abre `deb4me-wifi`.
- En un sistema Debian donde se haya replicado Deb4me: `deb4me-config-instalacion` si no existe `~/.config/deb4me/configurado`.

### `deb4me-config-instalacion`
Configuración guiada (live o sistema con Deb4me replicado): idioma/teclado, red/WiFi (delega en `deb4me-wifi`), atajos (`/usr/local/bin/atajos` canónico + enlace `~/bin/atajos`, sin alias local; `~/ATAJOS.md` y `~/.config/atajos/custom.md`), alias `wp` en `.zshrc`/`.bashrc`, elección de gestor de archivos (Thunar, PCManFM o ranger), navegador (Firefox ESR o qutebrowser) y fondos de pantalla. En live los cambios se conservan solo con persistencia USB. Se abre con `Win+c`.

### `deb4me-barra`
Gestiona la barra de estado: `deb4me-barra set base|i3blocks|polybar`, `show` y los modos internos `status`/`auto` usados por i3. `base` usa i3bar + i3status, `i3blocks` usa i3bar + i3blocks, y `polybar` añade una barra superior complementaria dejando i3bar de respaldo; si el programa o la configuración no están disponibles, vuelve a i3status.

### `deb4me-archivos` y `deb4me-navegador`
Lanzadores usados por `Win+g` y `Win+b`. Leen la preferencia en `~/.config/deb4me/archivos` (thunar/pcmanfm/ranger) y `~/.config/deb4me/navegador` (firefox-esr/qutebrowser/firefox); si no existe o el programa no está instalado, eligen el primer gestor/navegador disponible (ranger como último recurso para archivos).

### `stk`
Wrapper de STK sin parchear. Ofrece «Abrir STK» y un menú «Entorno» (atajos, guías, bienvenida, perfil, replicar). Al no modificar `stk.sh`, las actualizaciones upstream no rompen nada.

### `aplicar-perfil.sh` y `replicar.sh`
Aplican la configuración sobre un rootfs o un sistema vivo:

- En **sistema vivo (`DEST=/`)** no tocan `/etc/lightdm/lightdm.conf`, `/etc/sudoers.d`, Samba, particiones ni el shell del usuario. En live con `DEB4ME_LIVE=1` conservan los archivos existentes editados por el usuario (solo actualizan defaults intactos de otro perfil y `/etc/deb4me/profile`).
- **Respaldan** cada archivo sobrescrito en `/var/backups/deb4me-<fecha>/`.
- `--dry-run` muestra todos los cambios sin escribir nada.
- Se valida con `bash -n`, `zsh -n` e `i3 -C`.

## 6. Resaltado ANSI (detalle)

```
ATAJO_ON  = \033[1;93m   (negrita + amarillo brillante)
ATAJO_OFF = \033[0m
```

En el entorno de pruebas puede existir `NO_COLOR=1` o `TERM=dumb`; los scripts hacen `unset NO_COLOR` y fuerzan colores en fzf para que el resaltado no se pierda.
