# Deb4me — Arquitectura y construcción de ISO

## 1. Visión general

**Deb4me** es una ISO híbrida BIOS+UEFI de Debian 13 «trixie» x86_64, reproducible y configurable íntegramente en archivos de texto (`/etc`, `/etc/skel`, `~/.config`). La misma fuente de verdad sirve para:

- Construir la ISO con `live-build`.
- Aplicar la configuración sobre una Debian ya instalada con `replicar.sh`.
- Documentar la estructura para futuros mantenimientos.

El proyecto nace de congelar el entorno de trabajo actual (i3 + zsh + micro + STK + `atajos`) en un artefacto liviano (~450–650 MB ISO, ~180–350 MB RAM según perfil).

## 2. Estructura del repositorio

```
Deb4me/
├── build.sh                # Configura live-build, genera la ISO + .sha256 y la audita
├── VERSION                 # Versión (0.4.3)
├── README.md
├── config/                 # Overlays de live-build (copiados a build/config/)
│   ├── package-lists/      # Listas .list.chroot por perfil
│   ├── includes.chroot/    # Archivos que entran en rootfs (etc, skel, hooks)
│   └── includes.binary/    # Plantillas GRUB/Syslinux (generadas por hook)
├── paquetes-sistema/       # Listas de paquetes sin live-* para replicar.sh --paquetes
├── perfiles/
│   ├── common/             # Configuración compartida (ambos perfiles)
│   ├── estandar/           # Alacritty + PulseAudio + NetworkManager
│   └── minimo/             # xterm + ALSA + nmcli (GPU sin OpenGL)
├── herramientas/
│   ├── atajos              # Gestor fzf (lista, preview, submenús con color)
│   ├── bienvenida          # TUI primer arranque + marcador
│   ├── stk                 # Wrapper STK + entorno Deb4me
│   ├── replicar.sh         # Aplica config sobre Debian ya instalada
│   ├── aplicar-perfil.sh   # Aplica perfil a rootfs o sistema vivo
│   ├── deb4me-perfil       # Menú fzf para cambiar de perfil en caliente
│   ├── deb4me-session      # Sesión X propia (LightDM user-session=deb4me)
│   ├── deb4me-persistencia # Diagnóstico y preparación de la persistencia USB
│   ├── deb4me-wifi         # Diagnóstico y conexión WiFi (rfkill, firmware, nmcli/nmtui)
│   └── deb4me-config-instalacion # Configuración guiada (live o replicada)
├── perfiles/common/usr/share/xsessions/deb4me.desktop
├── vendor/stk/             # Copia de STK v7.2.5 sin parchear
├── tests/                  # validar.sh, revisar-iso.sh, datos-sensibles.py y hooks git
└── docs/
    ├── GUIA-DE-INICIO.md   # Primeros 10 minutos (primer arranque)
    ├── WIFI.md             # Guía WiFi: firmware, rfkill, diagnóstico y conexión
    ├── ATAJOS.md          # Chuleta completa (fuente de datos de atajos)
    ├── CONFIGURACION.md   # Archivos, perfiles y comportamiento (este repo)
    └── ARQUITECTURA.md    # Este archivo: cómo se construye la ISO
```

## 3. Configuración de live-build (`build.sh`)

### 3.1 Requisitos previos

```sh
sudo apt install live-build debootstrap xorriso squashfs-tools \
    grub-efi-amd64-bin grub-pc-bin syslinux-common mtools dosfstools
```

### 3.2 Ejecutar

```sh
cd /ruta/a/Deb4me
sudo ./build.sh
```

Entregables:
- `../Deb4me-0.4.3-amd64.iso` (BIOS + UEFI híbrida)
- `../Deb4me-0.4.3-amd64.iso.sha256` al lado de la ISO
- La ISO se audita automáticamente con `tests/revisar-iso.sh` al final de `build.sh`.

### 3.3 Opciones de `build.sh`

| Opción | Efecto |
|---|---|
| `--config-only` | Prepara el directorio de live-build sin construir la ISO |
| `--clean` | Borra `build/` y `build.log` |
| `--help` | Muestra ayuda |

### 3.4 Variables de entorno

- `BUILD_DIR` — Directorio de trabajo de live-build (por defecto `./build`)
- `OUT_DIR` — Donde se guarda la ISO final (por defecto `./`)
- `LOG` — Archivo de registro (`./build.log`)

### 3.5 Hooks clave

- **`config/hooks/normal/0900-deb4me-boot.binary`**: Ejecuta `generar_menu.sh` al final de la fase `binary`, generando `boot/grub/grub.cfg`, `boot/grub/loopback.cfg` e `isolinux/isolinux.cfg` con **4 opciones live**: Probar Mínimo (por defecto), Probar Estándar, Modo seguro (`nomodeset`) y Persistencia en USB.
- **`config/includes.chroot/usr/lib/live/config/1160-deb4me`**: Hook `live-config` que aplica el perfil. Lee `/proc/cmdline` y aplica:
  - `deb4me.profile=minimo` o `deb4me.profile=estandar` (por defecto `minimo`)
  - `deb4me.kbd=es|us` para teclado (el layout X11 se aplica en `deb4me-session`)
  - Crea un `/etc/lightdm/lightdm.conf` mínimo y limpio solo si falta o no tiene `user-session=deb4me` (`[Seat:*]` con `greeter-session=lightdm-greeter`, `greeter-hide-users=false`, `autologin-user=deb4me`, `autologin-user-timeout=0`, `autologin-session=deb4me` y `user-session=deb4me`), para respetar cambios del usuario con persistencia. Muestra el usuario `deb4me` si falla el autologin.
  - Fija la contraseña inicial `deb4me` solo si el hash sigue siendo el de live-config (`live`) o está bloqueado; con persistencia completa respeta la contraseña cambiada con `passwd`. Escribe `/etc/issue` con las credenciales iniciales y `/run/deb4me/persistencia` (`activa`/`fallida`) para que la sesión avise si la persistencia no se encontró.
  - Si el arranque no pasa `deb4me.profile=`, conserva el perfil guardado en `/etc/deb4me/profile` (con persistencia sobrevive el perfil elegido con `deb4me-perfil`).
  - En live usa `DEB4ME_LIVE=1` para no escribir respaldos en `/var/backups` dentro de RAM.
- **Sesión X**: LightDM arranca `user-session=deb4me` (`/usr/share/xsessions/deb4me.desktop` → `/usr/local/bin/deb4me-session`), que ejecuta i3 y abre la bienvenida en el primer arranque live. `~/.xsession` queda solo como respaldo para `startx`.
- **`config/includes.chroot/etc/sudoers.d/deb4me`**: Permite `sudo` sin contraseña al usuario `deb4me` en la **ISO viva** (modo 0440). No se instala automáticamente en sistemas Debian externos.
- **Usuario `deb4me`**: en live-build 13 ya no existen `--username`/`--hostname`; se fijan con `--bootappend-live "username=deb4me hostname=deb4me"` y en los menús de arranque (`generar_menu.sh`).

## 4. Perfiles

### 4.1 Perfil `estandar` (uso general)

- **Recursos**: Alacritty (terminal), PulseAudio (audio), NetworkManager (red sin applet).
- **Paquetes extra**: `alacritty pulseaudio pulseaudio-utils`
- **i3config**: Usa `pactl` para volumen; `nmcli`/`nmtui` para red; menú `Win+Shift+p` con sistema + atajos/guías/red.
- **Memoria estimada**: ~250–350 MB RAM en reposo.
- **ISO**: Incluye `alacritty`, `pulseaudio`, `network-manager`.

### 4.2 Perfil `minimo` (por defecto en la ISO, equipos antiguos)

- **Recursos**: `xterm`/`stterm` (sin OpenGL), ALSA (audio), `nmcli` (red).
- **i3config**: Usa `amixer` para volumen; red solo por comando.
- **Memoria estimada**: ~180–250 MB RAM en reposo.
- **ISO**: No activa `alacritty` ni `pulseaudio` (sus paquetes van en `deb4me.estandar.list.chroot` y `network-manager` en base para poder cambiar de perfil sin reconstruir la ISO).

### 4.3 Cambio de perfil en caliente

```sh
deb4me-perfil     # menú fzf: Estándar / Mínimo
deb4me-perfil estandar
deb4me-perfil minimo
```

El script `aplicar-perfil.sh` copia `/etc/skel`, ajusta `i3/config`, `zsh`, `lightdm`, y reinicia la sesión (se sugiere `Win+Shift+r`).

## 5. Herramientas incluidas

| Herramienta | Propósito |
|---|---|
| `atajos` | Gestor fzf de atajos (lista con resaltado negrita/amarillo, vista previa, menú de acciones). Binario canónico en `/usr/local/bin/atajos`; `~/bin/atajos` y `/etc/skel/bin/atajos` son enlaces simbólicos a él (sin copias duplicadas ni alias). |
| `bienvenida` | TUI de primer arranque (marcador `~/.config/bienvenida/visto`), reabrible con `bienvenida --force`. |
| `stk` | Wrapper que ofrece menú "Entorno": Abrir STK, atajos, guías, perfil, replicar. |
| `replicar.sh` | Aplica `i3`, `zsh`, `.config`, herramientas sobre una Debian instalada (solo archivos, sin particionar). |
| `aplicar-perfil.sh` | Aplica un perfil (`minimo`/`estandar`) a un rootfs o el sistema vivo; valida con `i3 -C` y `zsh -n`. |
| `deb4me-perfil` | Menú fzf para cambiar de perfil en caliente. |
| `deb4me-session` | Sesión X propia lanzada por LightDM (`deb4me.desktop`): entorno del perfil + i3 + guía/asistente automático. |
| `deb4me-persistencia` | Diagnostica el estado de la persistencia (cmdline, `/run/live/persistence`, `/proc/mounts`, particiones `persistence`, `persistence.conf`) y prepara un USB con `sfdisk` + `mkfs.ext4 -L persistence` + `persistence.conf` (`/ union`). Con espacio libre añade partición sin borrar la ISO (también en el USB de arranque); sin espacio solo borra un USB no-live tras confirmar `BORRAR`. Verifica tabla escrita (`sfdisk --dump`), partición reconocida por el kernel (`partx -a`/`mknod` + geometría), ext4, etiqueta y `persistence.conf` antes de informar de éxito. `--manual [DISCO]` muestra instrucciones y comandos paso a paso para terminal live (añadir partición al USB de arranque o preparar un USB dedicado). Sin dependencia de `parted`/`gdisk`. |
| `deb4me-wifi` | Diagnóstico y conexión WiFi sin applet: `--estado`, `--diagnostico`, `--activar`, `--listar`, `--conectar [SSID]` y asistente interactivo (`nmtui` incluido). Parsea la salida de `nmcli -t` respetando escapes y SSID con `:`, espacios o acentos; el selector `fzf` devuelve el SSID exacto (sin recortar ANSI con `cut`). Detecta rfkill, interfaces, módulos y firmware; no guarda contraseñas en logs. Guía: `docs/WIFI.md`. |
| `deb4me-barra` | Selector de barra: base i3bar+i3status, mejora i3blocks o polybar extra; usado como `status_command` y por `exec` de i3, con respaldo automático a i3status. |
| `wallpaper` / `wp` | Gestor de fondo de pantalla con fzf y vista previa: pack incluido `deb4me0_…`/`deb4me1…`, imágenes propias con `--add RUTA`, `--list`, `--set`, `--restore` y modo fill/stretch/center; alias `wp`. También disponible como opción 7 del configurador. |
| `deb4me-config-instalacion` | Configuración guiada (live o replicada): idioma/teclado, red/WiFi (delega en `deb4me-wifi`), STK, atajos unificados (`/usr/local/bin/atajos` + enlace `~/bin/atajos`, sin alias local), alias `wp`, gestor de archivos (Thunar/PCManFM/ranger), navegador (Firefox ESR/qutebrowser) y fondos de pantalla (elegir, añadir imágenes propias y listar). Se abre sola la 1ª sesión (`~/.config/deb4me/configurado`) y con `Win+c`. |
| `deb4me-archivos` | Lanza Thunar, PCManFM o ranger según `~/.config/deb4me/archivos` y lo instalado (`Win+g`). |
| `deb4me-navegador` | Lanza Firefox ESR, qutebrowser o el navegador disponible según `~/.config/deb4me/navegador` (`Win+b`). |
| `deb4me-extras` | Menú fzf para instalar paquetes opcionales (Thunar, PCManFM, Firefox ESR, qutebrowser, Geany, i3blocks, polybar) bajo demanda. |
| `deb4me-replicar` | Acceso directo a `replicar.sh` (usado por el wrapper `stk`). |
| `deb4me-configurar` | Gestor alterno de configuración: **WiFi primero**, reparar/completar paquetes, perfil, guías, STK. Se puede abrir desde terminal; `Win+c` abre la configuración guiada. |

**Paquetes incluidos/opcionales:** Firefox ESR está incluido en la ISO. Thunar, PCManFM, qutebrowser, i3blocks y polybar pueden instalarse con conexión a Internet desde `deb4me-config-instalacion`, `deb4me-extras` o `sudo apt install` (en live solo persisten con persistencia USB). La barra base (`i3bar` + `i3status`) no requiere paquetes extra.

## 6. Documentación del usuario

| Documento | Contenido |
|---|---|
| `docs/GUIA-DE-INICIO.md` | 10 minutos: iniciación rápida, teclado, perfil, red/WiFi, persistencia, contraseña, guías, STK, no volver a mostrar. |
| `docs/WIFI.md` | Guía WiFi: diagnóstico en PC real, firmware `non-free-firmware`, `rfkill`, conexión con `deb4me-wifi`/`nmcli`/`nmtui` y verificación de Internet. |
| `docs/ATAJOS.md` | Chuleta completa con categorías, descripciones, `deb4me-wifi` y resaltado ANSI documentado. |
| `docs/CONFIGURACION.md` | Archivos, perfiles, herramientas y comportamiento del sistema. |
| `docs/ARQUITECTURA.md` | Este archivo: cómo se construye la ISO y cómo funcionan los perfiles. |

## 7. Aplicar sobre Debian ya instalada (sin ISO)

```sh
# 1. Simulación (no escribe nada; recomendado primero)
sudo ./herramientas/replicar.sh --perfil estandar --dry-run

# 2. Aplicación real
sudo ./herramientas/replicar.sh --perfil estandar --usuario tu_usuario
# O mínimo:
sudo ./herramientas/replicar.sh --perfil minimo --usuario tu_usuario
```

El script:
1. Copia `$REPO/perfiles`, `$REPO/herramientas`, `$REPO/docs`, `$REPO/config`, `$REPO/paquetes-sistema` y `vendor/stk` a `/usr/local/share/deb4me`.
2. Ejecuta `aplicar-perfil.sh`, que escribe `/etc/deb4me/profile`, `/etc/skel`, `/usr/local/bin` y los archivos de `~/.config` que difieren.
3. **Respalda** cada archivo sobrescrito en `/var/backups/deb4me-<fecha>/`.
4. En sistema vivo **NO toca** `/etc/lightdm/lightdm.conf` ni `/etc/sudoers.d` (salvo `--autologin`), ni Samba, ni el shell del usuario.
5. Valida `bash -n` / `zsh -n` / `i3 -C`.

`--paquetes` lee `paquetes-sistema/*.list` y excluye explícitamente `live-boot`, `live-config`, `live-config-systemd` y `user-setup`.

## 8. Cambiar de perfil en un sistema ya configurado

```sh
deb4me-perfil     # menú fzf: elegir Mínimo o Estándar
# o bien:
deb4me-perfil minimo
deb4me-perfil estandar
```

Cambia `/etc/deb4me/profile`, reposiciona `TERMINAL`, y recarga `i3`/`zsh`.


## 9. Release live (sin instalador al disco)

A partir de la versión `0.4.0` Deb4me se publica como **ISO live** (probar/usar
en vivo, con opción de persistencia en USB). No incluye instalador propio al
disco. Para instalar Debian en un disco, usa el instalador oficial de Debian;
después puedes replicar la personalización con `herramientas/replicar.sh`
(`--dry-run` recomendado primero).

La ISO incluye:
- `firefox-esr` como navegador (`Win+b`).
- perfil `minimo` por defecto en el menú de arranque (mejor para equipos antiguos), opción `estandar`, modo seguro `nomodeset` y persistencia.
- usuario live `deb4me` (contraseña inicial `deb4me`, mostrada en menú/bienvenida/`/etc/issue`; cambiable con `passwd`, autologin, `sudo` sin contraseña solo en la sesión live).
- `deb4me-persistencia` y documentación clara de requisitos USB: partición ext4 con etiqueta exacta `persistence` y `persistence.conf` en la raíz con `/ union`; USB de 2 GB o más en total (recomendado 8 GB) o 512 MiB libres mínimos de persistencia; no hacen falta carpetas especiales.
- WiFi real: la ISO usa el área `non-free-firmware` e incluye firmware común (`firmware-iwlwifi`, `firmware-realtek`, `firmware-atheros`, `firmware-brcm80211`, `firmware-mediatek`, `firmware-libertas`, `firmware-ti-connectivity`, `firmware-ipw2x00`, `firmware-linux-free`, `wireless-regdb`) y herramientas de diagnóstico (`rfkill`, `iw`, `pciutils`, `usbutils`); `deb4me-wifi` guía el diagnóstico y la conexión (`docs/WIFI.md`).
- `atajos` unificado: un solo binario en `/usr/local/bin/atajos`; `~/bin/atajos` y `/etc/skel/bin/atajos` son enlaces simbólicos; no depende de rutas temporales del host.

## 10. Integración con STK

STK v7.2.5 se incluye en `vendor/stk/` sin parchear. El wrapper `/usr/local/bin/stk` ofrece un menú fzf "Entorno" con:

1. Abrir STK (`sudo stk.sh`)
2. Atajos (`atajos`)
3. Guía de iniciación (`bienvenida --force`)
4. Guías del sistema (`deb4me-guias`)
5. Cambiar perfil (`deb4me-perfil`)
6. Replicar en otra Debian (`replicar.sh`)
7. Salir

Además, `Win+Shift+p` en i3 gana `[a] atajos`, `[g] guías`, `[w] bienvenida`, `[n] red/WiFi` (`deb4me-wifi`) y `STK` delega al wrapper. No se modifica `stk.sh`, así las actualizaciones upstream no rompen nada.

## 11. Resolución de problemas de arranque

| Síntoma | Causa probable | Solución |
|---|---|---|
| BIOS muestra `isolinux>` o «menu.c32 not found» | Menú Syslinux usa un módulo que live-build no copia | Usar `UI vesamenu.c32` (ya corregido en `generar_menu.sh`) |
| No aparece ningún menú en UEFI | Secure Boot activo rechaza GRUB no firmado | Desactivar Secure Boot en la BIOS/UEFI |
| Arranca el kernel pero se queda cargando | `quiet` oculta el error | Los menús ya no usan `quiet`; leer el mensaje en pantalla |
| Arranca pero pide usuario/contraseña | Falló el autologin o se eligió entrar manualmente | Usuario `deb4me`, contraseña inicial `deb4me` (visible en el menú, bienvenida y `/etc/issue`) |
| Arranca desde Ventoy sin menú | Ventoy usa `loopback.cfg` | Usar `boot/grub/loopback.cfg` (generado automáticamente) |
| «No se encontró un medio de persistencia válido» | Falta partición ext4 con etiqueta exacta `persistence` o `persistence.conf` en su raíz | Arranca la opción normal y ejecuta `sudo deb4me-persistencia`; si el asistente falla o quieres hacerlo a mano, `sudo deb4me-persistencia --manual /dev/sdX` o sigue los comandos de `GUIA-DE-INICIO.md`. Si añades la partición al USB de arranque, reinicia y elige 4. Persistencia |
| El asistente de persistencia no crea la partición o da error | Tabla no escrita, partición no reconocida por el kernel o USB de arranque sin hueco | Revisa el error concreto (ya no muestra «Hecho» sin verificar tabla, partición, ext4, etiqueta y `persistence.conf`); usa `--manual /dev/sdX` para ver los comandos exactos o prepara un USB dedicado |
| `deb4me-wifi` falla al seleccionar/conectar una red | SSID con caracteres especiales o contraseña incorrecta | Actualiza a la ISO 0.4.3 (parser de `nmcli`/`fzf` corregido); si persiste, prueba `nmcli --ask device wifi connect "NOMBRE"` o `nmtui` |
| No aparece WiFi en un PC real (aunque en VM sí) | Falta firmware/driver o `rfkill` bloqueado | Ejecuta `deb4me-wifi --diagnostico`; en la ISO el firmware `non-free-firmware` ya va incluido. Revisa `sudo rfkill unblock all`, el interruptor físico/BIOS y `dmesg`; guía en `~/WIFI.md` |
| GRUB dice `file not found` | Falta `/live/vmlinuz` o `/live/initrd.img` | `generar_menu.sh` crea los enlaces estables; verificar con `xorriso -indev ISO -find /live` |

Para verificar una ISO sin arrancarla:

```sh
./tests/validar.sh
bash tests/revisar-iso.sh ../Deb4me-0.4.3-amd64.iso
(cd .. && sha256sum -c Deb4me-0.4.3-amd64.iso.sha256)
xorriso -indev ../Deb4me-0.4.3-amd64.iso -report_el_torito plain
grep -iE 'samba|smbd|nmbd' build/binary/live/filesystem.packages || echo "Sin Samba"
```

### Escáner de datos sensibles y hooks de git

`tests/datos-sensibles.py` (Python stdlib, sin dependencias) detecta contraseñas y tokens antes de
publicarlos en el repositorio, y se ejecuta dentro de `tests/validar.sh` (incluido `--self-test`,
que prueba reglas, falsos positivos y hooks reales en un repo git temporal aislado):

- **Alta precisión (también en binarios):** bloques de clave privada, tokens de GitHub/AWS/OpenAI/Slack/Google/Stripe, JWT y contraseñas en URLs.
- **Heurísticas en archivos propios** (excepto `vendor/`): asignaciones literales a `password`/`token`/`api_key`/`secret`… y direcciones de email (se permiten dominios `example.*`).
- **Datos personales locales:** `/home/<usuario>` y nombre de usuario (`pwd`), `hostname` y `git config user.email`, obtenidos en ejecución para no escribir datos personales en scripts versionados.
- **Tres modos git:** árbol de trabajo (`validar.sh`), índice (`--staged`, para `pre-commit`) y todos los commits nuevos a subir (`--pre-push`, leyendo stdin del hook para cazar secretos en commits intermedios ya borrados en `HEAD`).
- **Activación por clon:** `./tests/instalar-hooks.sh` fija `core.hooksPath=tests/hooks` en `.git/config` local (no pisa un `core.hooksPath` ajeno; `--desactivar` lo revierte).
- **Excepciones sin filtrar datos:** lista local no versionada `tests/.datos-sensibles.local` (en `.gitignore`), variables `DEB4ME_*`, o marcador en línea `datos-sensibles:allow` (solo exime heurísticas, nunca tokens reales). El escáner nunca imprime el valor del secreto en el mensaje de bloqueo.

## 12. Historial de versiones

### 0.4.3 — Persistencia verificada, fallback manual y WiFi corregido

- **`deb4me-persistencia`**: la preparación automática ahora comprueba de verdad el resultado antes de decir «Hecho»: tabla `sfdisk` con inicio/tamaño esperados (parser corregido para rutas `/dev/sdX`), nodo de partición creado con `partx -a`/`partx -u`/`mknod` y geometría real del kernel, `mkfs.ext4`, etiqueta `persistence` y `persistence.conf` con `/ union`. Si algo falla, devuelve error real (con la salida de `sfdisk`/`mkfs`) y remite a `--manual`.
- **Fallback manual**: nueva opción `sudo deb4me-persistencia --manual [DISCO]` con comandos paso a paso para terminal live: añadir partición de persistencia al USB de arranque en el espacio libre (sin borrar la ISO) o preparar un USB dedicado (borrando su contenido), con comprobaciones `lsblk`/`blkid`. Documentado en `docs/GUIA-DE-INICIO.md` (Casos A y B) y en las guías de configuración/arquitectura.
- **WiFi**: corregido error al seleccionar red en `deb4me-wifi`. Se elimina `cut -d'│'` (fallaba con el separador UTF-8 y devolvía SSID vacío); el menú `fzf` usa tabulador + `--with-nth=1` y devuelve el SSID exacto, y el parsing de `nmcli -t` respeta escapes `\:`/`\\` y SSID con espacios, acentos o dos puntos. Conexión con `nmcli --wait 45` y mensajes de diagnóstico más claros.
- **Versión**: `VERSION` = `0.4.3`; ISO objetivo `Deb4me-0.4.3-amd64.iso` + `.sha256`.

### 0.4.2 — WiFi real en PC, `atajos` unificado y auditoría ampliada

- **WiFi real**: `build.sh` activa el área `non-free-firmware`; la ISO incluye los firmware WiFi más comunes (`firmware-iwlwifi`, `firmware-realtek`, `firmware-atheros`, `firmware-brcm80211`, `firmware-mediatek`, `firmware-libertas`, `firmware-ti-connectivity`, `firmware-ipw2x00`, `firmware-linux-free`, `wireless-regdb`) y herramientas de diagnóstico (`rfkill`, `iw`, `pciutils`, `usbutils`). Nueva herramienta `deb4me-wifi` (`--estado`, `--diagnostico`, `--activar`, `--listar`, `--conectar [SSID]`, asistente con `nmtui`) y guía `docs/WIFI.md` (`~/WIFI.md`), integrada en bienvenida, configuración guiada (`Win+c`), `deb4me-configurar` y el menú `[n]` de i3.
- **`atajos` unificado**: un único binario canónico `/usr/local/bin/atajos`; `~/bin/atajos` y `/etc/skel/bin/atajos` son enlaces simbólicos; `.zshrc`/`.bashrc` dejan de usar `alias atajos=` y el configurador elimina alias antiguos. Temporales en `${TMPDIR:-/tmp}` con caída a `/tmp` y búsqueda de `ATAJOS.md` en el home y respaldos del sistema (no depende de `/tmp/opencode` ni de rutas del host).
- **Auditoría y pruebas**: `tests/revisar-iso.sh` comprueba también `deb4me-wifi`, `WIFI.md`, el enlace de `atajos` y la coherencia de `VERSION`; `tests/validar.sh` valida firmware, área `non-free-firmware`, guía WiFi y enlaces simbólicos.
- **Versión**: `VERSION` = `0.4.2`; ISO objetivo `Deb4me-0.4.2-amd64.iso` + `.sha256`.

### 0.4.1 — Credenciales visibles, persistencia clara y sin pisar cambios live

- **Credenciales live visibles y cambiables**: usuario `deb4me`, contraseña inicial `deb4me` mostrada en menú de arranque, `/etc/issue` y bienvenida; se puede cambiar con `passwd`. El hook 1160 solo aplica la contraseña inicial si sigue la de live-config (`live`) o está bloqueada, así que no pisa una contraseña cambiada con persistencia completa.
- **Persistencia USB**: opción de menú con `persistence` (sin restringir a `removable`, compatible con más USB) y sin forzar perfil, para conservar el último perfil guardado; documentación con `/ union` para persistencia completa y `/home union` solo para home; aviso visible en la sesión si se pidió persistencia y no se encontró medio válido, y estado de persistencia en la bienvenida.
- **Diagnóstico y preparación de persistencia**: nueva herramienta `deb4me-persistencia` (opción 9 de la bienvenida y aviso de sesión; `sudo deb4me-persistencia [--estado|--listar|--preparar DISCO]`). Detecta por qué falló (sin partición, etiqueta con mayúsculas/espacio insuficiente, `persistence.conf` ausente) y prepara un USB con partición ext4 `persistence` + `/ union` usando `sfdisk`/`mkfs.ext4` sin `parted`: añade partición en espacio libre sin borrar la ISO (también en el USB de arranque, activa tras reiniciar) o, solo en un USB no-live y tras escribir `BORRAR`, lo formatea. La guía documenta requisitos mínimos (USB 2 GB+, recomendado 8 GB+, 512 MiB libres de persistencia) y que no hacen falta carpetas especiales.
- **Persistencia sin resets**: en live, `aplicar-perfil.sh` conserva archivos editados por el usuario (home y `/etc`), actualizando solo defaults intactos de otro perfil; `deb4me-perfil` pasa `DEB4ME_LIVE=1` para no pisar configuración en vivo; el hook no reescribe `lightdm.conf` si el usuario ya lo cambió.
- **Bienvenida**: se muestra en cada arranque live hasta elegir «No volver a mostrar» (`~/.config/bienvenida/visto`), indica credenciales y permite cambiarlas; Firefox ESR ya aparece como incluido.
- **Versión**: `VERSION` = `0.4.1`; ISO objetivo `Deb4me-0.4.1-amd64.iso` + `.sha256`.

### 0.4.0 — Release live estable (sin instalador al disco)

- **Instalador al disco retirado**: se elimina `deb4me-instalar` y toda la ruta de instalación automática/particionado. Deb4me se publica como ISO live.
- **Menú de arranque live**: Mínimo por defecto, Estándar, Modo seguro (`nomodeset`) y Persistencia en USB. Sin `quiet`, sin `deb4me.install`.
- **Navegador incluido**: `firefox-esr` en la ISO (`Win+b` funcional en live).
- **Privacidad reforzada**: `tests/revisar-iso.sh` audita la ISO/squashfs (arranque, dueños UID/GID, rutas sensibles, secretos/datos personales en contenido); `datos-sensibles.py` detecta EXIF en JPG/PNG; `build.sh` genera `.sha256` y ejecuta la auditoría automáticamente.
- **Live coherente**: perfil mínimo por defecto también en `/etc/skel` y hook 1160; `DEB4ME_LIVE=1` evita respaldos en RAM; teclado XKB aplicado en `deb4me-session`; `replicar.sh` sin `live-*` ni `sudoers` fijo.
- **STK sincronizado** desde `~/STK` sin `.git` ni `img`.

### 0.3.6 — Instalador al disco funcional (fin de salida 1)

- **Errores visibles**: se comprueban explícitamente `sfdisk`, `mkfs.vfat`, `mkfs.ext4` y los `mount` del destino, con mensajes claros en lugar de una salida silenciosa.
- **Validación**: `tests/validar.sh` comprueba que el instalador usa `lsblk -lnpo` y no la variante con árbol. Instalación completa probada sobre disco de prueba en Debian 13: particionado GPT, debootstrap, paquetes del perfil, usuario, `aplicar-perfil.sh`, `/etc/skel`, preferencias, LightDM, GRUB BIOS+UEFI (con `BOOTX64.EFI`) y cierre con código 0.
- **Diagnóstico claro**:
  - `aplicar-perfil.sh` informa de su propia línea y comando si aborta dentro del chroot o del sistema.
  - `deb4me-config-instalacion` y `deb4me-configurar` registran avisos/errores y fallos inesperados en `~/.local/state/deb4me/configuracion.log` y `~/.local/state/deb4me/gestion.log`; `deb4me-session` indica dónde revisar el error antes de cerrar la terminal.

### 0.3.5 — Pack de wallpapers con alias `wp`, imágenes propias y protección contra datos sensibles

- **Pack de wallpapers en la ISO**: `perfiles/common/etc/skel/Imágenes/wallpapers/` (6 JPG + `LEEME.txt` y `deb4me-wall.sh`) llega vía `/etc/skel` al home del usuario live y del instalado; `aplicar-perfil.sh` asegura `chown` recursivo de `~/Imágenes`. Incluye `deb4me0_debian_crimson_fold.jpg` y `deb4me1.jpg`…`deb4me5.jpg`. No se prefija fondo por defecto (`~/.config/wallpaper/actual` no existe hasta elegir).
- **Alias `wp`**: `alias wp="wallpaper"` en `.zshrc` de skel; integrado también en `atajos` (lanzable y documentado en `ATAJOS.md` sincronizado). El configurador lo asegura además en `.bashrc`. `wp` y `wallpaper` abren el selector fzf con vista previa.
- **Imágenes propias**: `wallpaper --add ARCHIVO_O_CARPETA` copia las imágenes compatibles a `~/Imágenes/wallpapers` sin sobrescribir (sufijos `_2`, `_3`…), y `--list` muestra la galería; `--mode fill|stretch|center` se guarda y se restaura junto al fondo.
- **Configurador**: nueva opción 7 «Fondos de pantalla» en `deb4me-config-instalacion` para elegir, añadir imágenes propias, listar y reaplicar el último fondo; actualiza alias y documentación del home.
- **Escáner de datos sensibles**: `tests/datos-sensibles.py` (claves privadas, tokens, contraseñas literales, emails y datos personales del equipo leídos en ejecución). Integrado en `tests/validar.sh` y con auto-pruebas (`--self-test`) unitarias y E2E en git temporal.
- **Hooks git**: `tests/hooks/pre-commit` y `pre-push` activables con `tests/instalar-hooks.sh` (`core.hooksPath=tests/hooks`). Excepciones locales privadas en `tests/.datos-sensibles.local` (en `.gitignore`).

### 0.3.4 — Barra de estado configurable (base, i3blocks y polybar)

- **Barra base**: `i3bar + i3status` siempre disponible en ambos perfiles, sin dependencias extra.
- **Instalador**: nueva opción `--barra base|i3blocks` y pregunta en el asistente; con `i3blocks` instala el paquete y guarda la preferencia en `~/.config/deb4me/barra`.
- **Nuevo `deb4me-barra`**: `show`, `set base|i3blocks|polybar`, `status` para `i3bar` (con vuelta a `i3status` si falta `i3blocks` o su configuración) y `auto` para lanzar `polybar` como complemento.
- **`deb4me-extras`**: añade `i3blocks` y `polybar`; activa la barra elegida al instalarlos.
- **Dotfiles**: configuración de módulos en `~/.config/i3blocks/config` y barra superior opcional en `~/.config/polybar/config.ini`.
- **Documentación y validación**: guía de inicio, configuración, arquitectura, bienvenida y `tests/validar.sh` actualizados.

### 0.3.3 — Idioma mejorado, navegador y gestor de archivos opcionales

- **Navegador opcional**: elección entre Firefox ESR, qutebrowser o ninguno (`--navegador`), instalado al disco durante la instalación.
- **Gestor de archivos opcional**: elección entre Thunar, PCManFM o ranger (`--archivos`), con preferencia guardada en `~/.config/deb4me/archivos`.
- **Lanzadores**: nuevo `deb4me-navegador` (`Win+b`) y `deb4me-archivos` (`Win+g`) con soporte de Thunar, PCManFM y ranger.
- **Configuración guiada**: `deb4me-config-instalacion` añade paso de navegador y amplía el gestor de archivos; `deb4me-extras` incorpora PCManFM y qutebrowser.

### 0.3.2 — Menú claro y home instalado completo

- **Menú de arranque simplificado a 4 opciones**: Probar Estándar, Probar Mínimo, Instalar en el disco y Persistencia (se elimina la entrada redundante Mínimo+Persistencia y el submenú GRUB «Otras opciones»).
- **Instalador**: escribe un `lightdm.conf` mínimo con `autologin-user`, `autologin-session=deb4me` y `user-session=deb4me` (corrige que antes no se añadía `autologin-user` por el formato `# autologin-user = ...` de Debian 13). Copia todo `/etc/skel`, crea `~/STK/` y los accesos visibles `~/bin/atajos`, `~/bin/stk`, `~/bin/deb4me-config-instalacion` y `~/GUIA-DE-INICIO.md`.
- **Visible en home**: `aplicar-perfil.sh` y la ISO viva también instalan esos accesos visibles en `/etc/skel` (y en el home del usuario vivo), además de `ATAJOS.md`.
- **Sesión**: `deb4me-session` prefiere `xterm` para lanzar instalador/configuración/bienvenida, más fiable que `i3-sensible-terminal` en una ISO/VM.
- **Replicar**: `replicar.sh --autologin` robustece los `sed` para el formato con espacios de `lightdm.conf` y añade `autologin-user` si falta.

### 0.3.1 — Sesión propia, instalador interactivo y wizard funcional

- **Sesión X propia**: LightDM `user-session=deb4me` (`deb4me.desktop` → `deb4me-session`). Corrige el fallo por el que `~/.xsession` nunca se ejecutaba (LightDM lanzaba `i3` directamente y no abría nada).
- **Wizard post-instalación**: `deb4me-config-instalacion` corregido y lanzado en la primera sesión del sistema instalado (marcador `~/.config/deb4me/configurado`): idioma/teclado, red, STK, atajos+alias, Thunar/ranger. `Win+c` lo abre.
- **Instalador al disco**: contraseña real (antes fijaba `deb4me`), locale+teclado persistentes, `lightdm.conf` robusto, `/etc/skel` del perfil elegido sin restos, GRUB BIOS+UEFI con respaldo extraíble.
- **ISO viva**: añadidos `grub-common/grub2-common/grub-efi-amd64-bin/grub-pc-bin`, `gpgv`, `initramfs-tools`, `wpasupplicant`, `xserver-xorg` y `lightdm-gtk-greeter`; `sudoers.d/deb4me` en modo 0440 y NOPASSWD solo en vivo.

### 0.3.0 — Configuración post-instalación automática

- **Script de configuración**: `deb4me-config-instalacion` (lanzado automáticamente al entrar) configura: idioma/teclado, red/WiFi, repo STK, script de atajos con alias, y elección de gestor de archivos (Thunar/ranger).
- Problema detectado en pruebas: `.xsession` no se ejecutaba con `user-session=i3` y la entrada de instalación no lanzaba nada; corregido en 0.3.1.

### 0.2.0 — Arranque corregido, instalador completo y gestor de configuración

- **Arranque BIOS/UEFI**: `isolinux.cfg` usa `UI vesamenu.c32` (live-build no incluye `menu.c32`), `insmod part_gpt`, menús sin `quiet` para ver errores.
- **ISO live**: `config/` se incluye dentro de `/usr/local/share/deb4me` para replicación/auditoría. La ISO no instala en disco por sí misma.
- **Gestión tras instalar**: `deb4me-configurar` empieza por **WiFi por teclado** (`nmcli`/fzf, sin applet ni ratón), permite reparar/completar la instalación, cambiar perfil y abrir guías/STK/atajos.
- **Thunar opcional**: fuera de las listas; `Win+g` abre Thunar si se instaló, si no ranger; instalar con `deb4me-extras`.
- **Otros**: `/etc/skel` precargado antes de crear `deb4me`; `user-setup` explícito; `deb4me-replicar` para la opción 6 de `stk`; `validar.sh` ampliado.

### 0.1.0 — Primera construcción

- Estructura base, dos perfiles, hooks live-config/binary, STK sin parchear, `atajos`, `bienvenida` y documentación.

## 13. Futuras mejoras (cuando haya tiempo)

- Añadir soporte 32-bit (i386) basándose en Debian 12.
- Integrar Calamares o el instalador de texto como alternativa gráfica.
- Soporte multi-idioma en la guía de iniciación.
- Embalar `starship.toml` por hardware (GPU antigua vs moderna).

---

*Este documento es la fuente de verdad para la estructura de la ISO. Cuando alguien pregunte "¿cómo se construye Deb4me?", remitir a `docs/ARQUITECTURA.md`.*
