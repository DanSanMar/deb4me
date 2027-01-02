# Deb4me — Guía de inicio (ISO live)

## 1. Arrancar

El menú de arranque tiene 3 opciones, en este orden:

| Opción | Parámetro | Para qué sirve |
|---|---|---|
| **1. Probar Deb4me — Mínimo (por defecto)** | `deb4me.profile=minimo` | Arranca la ISO sin instalar, pensado para equipos antiguos/poco potentes (xterm + ALSA) |
| **2. Probar Deb4me — Estándar liviano** | `deb4me.profile=estandar` | Arranca la ISO sin instalar (Alacritty + PulseAudio + NetworkManager) |
| **3. Modo seguro (nomodeset, perfil mínimo)** | `nomodeset` | Igual que mínimo pero sin aceleración KMS (útil si hay pantalla negra) |

Deb4me es una **ISO solo live**, pensada para equipos antiguos o de bajos
recursos: no hay modo de persistencia ni instalador al disco. Las opciones
**no tocan los discos del equipo**: arrancan desde el USB/RAM y los cambios se
pierden al apagar. Para instalar Debian en disco usa el instalador oficial de
Debian y luego, si quieres, aplica la personalización con `replicar.sh` (ver
`docs/CONFIGURACION.md`).

Teclado por defecto: español (`es`, pc105). Para otro idioma añade `deb4me.kbd=us`
(u otro código de 2 letras) en la línea de arranque.

### Credenciales del modo live

- **Usuario:** `deb4me`
- **Contraseña inicial:** `deb4me` (se muestra también en el menú de arranque, en la bienvenida y en `/etc/issue`)
- **Cambiarla:** `passwd` (en la sesión live; al reiniciar vuelve a la contraseña inicial)
- **`sudo`:** disponible sin contraseña para `deb4me` dentro de la sesión live
- **Autologin:** entra automáticamente en i3 (sesión `deb4me-session`)
- **Si falla el autologin:** la pantalla de login muestra el usuario `deb4me`; entra con la contraseña inicial `deb4me`

> No se guarda ninguna contraseña personal en la ISO: la contraseña inicial
> `deb4me` es genérica y se puede cambiar con `passwd`. Si el autologin fallara
> y apareciera la pantalla de login, entra con `deb4me` / `deb4me`.

En modo live los cambios se pierden al reiniciar: la ISO no guarda
configuración, documentos, contraseñas WiFi ni la contraseña cambiada. Copia lo
que necesites a un USB o a la red antes de apagar.

### Modo live sin persistencia

- No hay opción de persistencia en el menú de arranque ni preparación de USB:
  arranca cualquiera de las 3 opciones y usa Deb4me en vivo.
- La contraseña inicial `deb4me`, la conexión WiFi y los archivos creados en
  `~` se pierden al apagar o reiniciar.
- Si cambias de perfil con `deb4me-perfil`, el cambio dura solo hasta reiniciar;
  en el siguiente arranque elige Mínimo o Estándar en el menú de arranque.
- Para conservar datos, cópialos a un USB aparte o a la red antes de apagar.

## 2. La guía interactiva

Al arrancar la ISO se abre **`bienvenida`**, una guía con fzf que explica los
pasos esenciales, muestra usuario/contraseña y permite ejecutar acciones. Se
abre en cada arranque hasta que elijas la opción **9. ✓ No volver a mostrar**.
Para volver a abrirla:

```sh
bienvenida --force
```

Para que no aparezca más: opción **9. ✓ No volver a mostrar** (crea `~/.config/bienvenida/visto`).

## 3. Atajos esenciales

`Win` = tecla Windows (`Mod4`). En teclado español la tecla de la derecha es **`ñ`**.
En i3, **`k` = abajo** y **`l` = arriba** (patrón girado, no Vim).

| Atajo | Acción |
|---|---|
| `Win + Enter` | Abrir terminal (Alacritty o xterm según perfil) |
| `Win + d` | Lanzador dmenu |
| `Win + a` | Ranger (gestor de archivos en terminal) |
| `Win + b` | Navegador (Firefox ESR) |
| `Win + g` | Thunar o PCManFM si se instaló; si no ranger |
| `Win + q` | Cerrar ventana activa |
| `Win + j / k / l / ñ` | Mover foco (izq / abajo / arriba / der) |
| `Win + Shift + j / k / l / ñ` | Mover ventana activa |
| `Win + 1…0` | Escritorios (`1: Base` … `5: Inco`, `6`…`10`) |
| `Alt + Tab` | Selector de ventanas (rofi) |
| `Win + Shift + p` | Menú de sistema y herramientas Deb4me |

El listado completo está en `ATAJOS.md` (en tu carpeta personal) y en el gestor interactivo:

```sh
atajos
```

Los atajos aparecen en **negrita amarilla brillante**; puedes filtrar, ejecutar la acción, copiar la tecla o abrir el archivo de configuración. `atajos --list` imprime texto plano para scripts.

## 4. Red / WiFi sin applet

Deb4me no arranca `nm-applet` ni tiene botón de WiFi en la barra: **todo se hace por teclado**.
La ISO incluye firmware WiFi (`non-free-firmware`: Intel, Realtek, Atheros, Broadcom,
MediaTek, Marvell/Libertas, TI, IPW2x00) y herramientas de diagnóstico (`rfkill`, `iw`,
`lspci`, `lsusb`). Guía completa: **`~/WIFI.md`** (`docs/WIFI.md`).

- **Asistente (recomendado):** `deb4me-wifi` o desde `Win + c` → **2. Red / WiFi**, desde la bienvenida (**4. Red y WiFi**) o desde `Win + Shift + p` → `[n] red` (abre `deb4me-wifi`).
  Muestra el estado, permite elegir red con `fzf`, pide la contraseña sin mostrarla, admite redes ocultas y verifica la conexión.
- **Diagnóstico si no conecta en un PC real:**

```sh
deb4me-wifi --estado        # NetworkManager, radio, rfkill e interfaz WiFi
deb4me-wifi --diagnostico   # interfaz, driver, firmware, rfkill, lspci/lsusb y dmesg
deb4me-wifi --activar       # desbloquea rfkill y enciende la radio/NetworkManager
```

  Si no aparece ninguna interfaz WiFi pero hay hardware, normalmente falta firmware o el driver no se cargó; revisa `sudo dmesg | grep -i firmware`. Si aparece bloqueado, usa `sudo rfkill unblock all` y comprueba el interruptor físico/BIOS.
- **Método rápido en terminal:**

```sh
nmcli device wifi list
nmcli --ask device wifi connect "NOMBRE_RED"
ping -c 1 debian.org
```

- **Modo texto completo:** `nmtui` (también desde el asistente `deb4me-wifi`).

Para redes ocultas, el asistente permite escribir el SSID manualmente. Si conecta pero no navega, comprueba DNS/router con `ping -c2 1.1.1.1` y `cat /etc/resolv.conf`.

## 5. Configuración (`Win + c`)

`deb4me-config-instalacion` ofrece:

1. **Idioma y teclado** — layout y locale.
2. **Red / WiFi** — asistente `deb4me-wifi` (estado, conexión, diagnóstico, `rfkill` y `nmtui`).
3. **Atajos** — comando del sistema `atajos` (`/usr/local/bin/atajos`; `~/bin/atajos` es un enlace), `~/ATAJOS.md` y `~/.config/atajos/custom.md`.
4. **Gestor de archivos** — Thunar, PCManFM o ranger.
5. **Navegador** — Firefox ESR o qutebrowser.
6. **Fondos de pantalla** — pack Deb4me, imágenes propias y selector `wp`.
7. **Terminar** — marca la configuración como completada.

En live, instala paquetes solo si hay Internet y recuerda que se pierden al
reiniciar (la ISO no guarda cambios).

## 6. Fondos de pantalla e imágenes propias

- `wp` abre el selector de fondos con vista previa (alias de `wallpaper`).
- `Win + Shift + w` o `Win + Shift + p` → `[f]ondo` también lo abre.
- `wp --add /ruta/imagen.jpg` (o una carpeta) copia tus imágenes a `~/Imágenes/wallpapers` sin sobrescribir nombres.
- `wp --list` lista los fondos disponibles; `wp --restore` reaplica el último.

## 7. Perfiles

| | Mínimo (por defecto) | Estándar |
|---|---|---|
| Terminal | `xterm` | `alacritty` |
| Audio | ALSA (`amixer`) | PulseAudio (`pactl`) |
| Navegador | Firefox ESR | Firefox ESR |
| Red | NetworkManager (`nmcli`/`nmtui`) | NetworkManager (`nmcli`/`nmtui`) |

Para cambiar de perfil en la sesión viva:

```sh
deb4me-perfil
```

El perfil elegido con `deb4me-perfil` dura solo hasta reiniciar. En el
siguiente arranque elige Mínimo o Estándar en el menú de GRUB/Syslinux.

## 8. STK (herramientas del sistema)

```sh
sudo stk
```

Desde i3: `Win + Shift + p` → `[s] STK` o `[S] STK (sudo)`. También: `Win + t` (tmux), `Win + a` (ranger), `Win + e` (micro).

## 9. Verificar una ISO descargada

```sh
sha256sum -c Deb4me-0.5.0-amd64.iso.sha256
```

## 10. Documentación

- `ATAJOS.md` — chuleta completa (también en `~`).
- `WIFI.md` — diagnóstico, firmware, rfkill y conexión WiFi (también en `~`).
- `docs/CONFIGURACION.md` — archivos, perfiles y comportamiento.
- `docs/ARQUITECTURA.md` — cómo se construye la ISO y cómo replicar la personalización.
