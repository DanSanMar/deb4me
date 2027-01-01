# Deb4me — Guía de inicio (ISO live)

## 1. Arrancar

El menú de arranque tiene 4 opciones, en este orden:

| Opción | Parámetro | Para qué sirve |
|---|---|---|
| **1. Probar Deb4me — Mínimo (por defecto)** | `deb4me.profile=minimo` | Arranca la ISO sin instalar, pensado para equipos antiguos/poco potentes (xterm + ALSA) |
| **2. Probar Deb4me — Estándar liviano** | `deb4me.profile=estandar` | Arranca la ISO sin instalar (Alacritty + PulseAudio + NetworkManager) |
| **3. Modo seguro (nomodeset, perfil mínimo)** | `nomodeset` | Igual que mínimo pero sin aceleración KMS (útil si hay pantalla negra) |
| **4. Persistencia — guardar cambios en USB** | `persistence` | Guarda cambios (y conserva el último perfil guardado) en una partición/archivo de persistencia del USB |

Las opciones **no tocan los discos del equipo**: arrancan la ISO en modo vivo.
No hay instalador al disco propio de Deb4me: para instalar Debian en disco usa
el instalador oficial de Debian y luego, si quieres, aplica la personalización
con `replicar.sh` (ver `docs/CONFIGURACION.md`).

Teclado por defecto: español (`es`, pc105). Para otro idioma añade `deb4me.kbd=us`
(u otro código de 2 letras) en la línea de arranque.

### Credenciales del modo live

- **Usuario:** `deb4me`
- **Contraseña inicial:** `deb4me` (se muestra también en el menú de arranque, en la bienvenida y en `/etc/issue`)
- **Cambiarla:** `passwd` (en la sesión live; se conserva si usas persistencia completa `/ union`)
- **`sudo`:** disponible sin contraseña para `deb4me` dentro de la sesión live
- **Autologin:** entra automáticamente en i3 (sesión `deb4me-session`)
- **Si falla el autologin:** la pantalla de login muestra el usuario `deb4me`; entra con la contraseña inicial `deb4me`

> No se guarda ninguna contraseña personal en la ISO: la contraseña inicial
> `deb4me` es genérica y se puede cambiar con `passwd`. Si el autologin fallara
> y apareciera la pantalla de login, entra con `deb4me` / `deb4me`.

En modo live normal los cambios se pierden al reiniciar. Para conservar
configuración, documentos, contraseñas WiFi o la contraseña cambiada, arranca
la opción **Persistencia en USB** en cada arranque (el menú de arranque sale
siempre; elige esa opción) y usa un USB preparado con soporte de persistencia.
La partición/volumen de persistencia es personal: nunca la subas a un
repositorio público.

### Persistencia en USB (cómo prepararla)

La opción **4. Persistencia** del menú de arranque **no formatea ni pregunta por
el USB**: solo busca un medio de persistencia y, si no lo encuentra, avisa de
que los cambios no se guardarán. Ese aviso («no se encontró un medio de
persistencia válido») significa normalmente que el USB solo lleva la ISO
copiada con `dd`/`cp` o Ventoy, y aún no tiene una partición preparada.

Requisitos mínimos:

- **USB de 2 GB o más** si llevas la ISO y la persistencia en el mismo USB
  (la ISO ocupa cerca de 1 GB con los firmware WiFi incluidos y la partición
  necesita al menos 512 MiB libres; recomendado un USB de 8 GB o más). Para un
  segundo USB dedicado solo a persistencia, basta con 512 MiB libres, aunque se
  recomiendan varios GB.
- Una **partición ext4** (recomendado; no uses FAT/vfat para `/ union`) con la
  etiqueta exacta `persistence` (minúsculas, sin espacios).
- Un archivo **`persistence.conf`** en la raíz de esa partición con:
  `/ union`.
- **No hacen falta carpetas especiales.** El resto del USB puede seguir
  conteniendo la ISO u otros archivos.

`/ union` guarda **todo el sistema** (home, `/etc`, contraseña, paquetes
instalados); `/home union` guarda solo `/home`. Para una experiencia tipo
sistema instalado usa `/ union`.

#### Prepararla desde la propia ISO (recomendado)

Arranca cualquier opción live (por ejemplo **1. Probar Deb4me — Mínimo**),
conecta el USB que quieras usar y ejecuta el asistente incluido en la ISO:

```sh
sudo deb4me-persistencia
```

El asistente muestra el estado actual, explica los requisitos y lista los USB
detectados. También puedes usar directamente:

```sh
sudo deb4me-persistencia --estado          # diagnóstico + requisitos (no modifica nada)
sudo deb4me-persistencia --listar          # USB detectados y espacio libre
sudo deb4me-persistencia --preparar /dev/sdX  # preparar un USB concreto (pide confirmación)
```

Qué hace `--preparar`:

- Si el USB tiene **espacio libre suficiente**, añade una partición ext4
  etiquetada `persistence` y crea `persistence.conf` **sin borrar** lo que ya
  contiene (sirve también para el propio USB de arranque que lleva la ISO).
- Si es el **USB de arranque live**, los cambios no se usan en la sesión actual:
  **reinicia y elige 4. Persistencia** para activarla.
- Si el USB no tiene espacio libre y **no** es el de arranque, avisa de que se
  borrará todo y solo lo hace tras escribir `BORRAR` para confirmar.
- Si ya existe una partición `persistence` ext4, revisa que `persistence.conf`
  tenga `/ union` (o lo crea si falta).

También puedes abrirlo desde la bienvenida: opción **9. Persistencia USB**, o
desde el aviso que aparece al iniciar sesión si arrancaste con Persistencia y
falló (pulsa Enter para abrir el asistente).

#### Prepararla a mano (alternativa)

Si prefieres hacerlo desde otro sistema Linux, cambia `sdX` por tu dispositivo
**sin** número y **sin equivocarte de disco**:

```sh
# 0) Comprueba el dispositivo y desmonta sus particiones
lsblk -f

# 1) Copiar la ISO al USB (esto borra el USB; la ISO es híbrida BIOS/UEFI)
sudo cp Deb4me-0.4.2-amd64.iso /dev/sdX && sync

# 2) Ver el espacio libre que queda detrás de la ISO
sudo sfdisk --list-free /dev/sdX
# Añadir una partición Linux que ocupe todo ese espacio libre
# (sustituye INICIO por el número de la columna "Start"; suele ser la partición 3)
echo 'start=INICIO, type=83' | sudo sfdisk --append /dev/sdX

# 3) Formatear en ext4 con la etiqueta exacta y crear persistence.conf
sudo mkfs.ext4 -L persistence /dev/sdX3
sudo mkdir -p /mnt/persist
sudo mount /dev/sdX3 /mnt/persist
echo '/ union' | sudo tee /mnt/persist/persistence.conf
sync
sudo umount /mnt/persist
```

Comprueba antes de arrancar:

```sh
lsblk -f /dev/sdX                 # debe mostrar LABEL persistence y FSTYPE ext4
sudo blkid /dev/sdX3              # LABEL="persistence" TYPE="ext4"
sudo mount /dev/sdX3 /mnt/persist && cat /mnt/persist/persistence.conf && sudo umount /mnt/persist
# debe imprimir exactamente: / union
```

Luego arranca el USB y elige **4. Persistencia — guardar cambios en USB**
cada vez que enciendas. El menú de arranque siempre aparece: es normal en una
ISO live. Las otras opciones no guardan cambios. La opción Persistencia
conserva el último perfil elegido con `deb4me-perfil` (si es el primer arranque,
usa el perfil mínimo).

Si arrancas la opción Persistencia pero falta la partición/`persistence.conf`,
Deb4me muestra un aviso al iniciar sesión explicando que los cambios no se
guardarán (y no finge que la persistencia funciona). Desde ese aviso puedes
pulsar Enter para abrir `sudo deb4me-persistencia`; también verás el estado de
la persistencia en la bienvenida (opción **9. Persistencia USB**) y en la
opción **5. Contraseña y autologin**.

Para que los cambios sobrevivan a un **apagado completo**:

- Usa `/ union` (no solo `/home union`) si quieres conservar también
  contraseña, paquetes y configuración del sistema.
- Espera a que el equipo termine de apagarse antes de desenchufar el USB
  (o ejecuta `sync` antes de apagar) para que se vuelquen los datos.
- Comprueba con `lsblk -f` que la etiqueta es exactamente `persistence` y que
  `persistence.conf` está en la raíz de esa partición.

## 2. La guía interactiva

Al arrancar la ISO se abre **`bienvenida`**, una guía con fzf que explica los
pasos esenciales, muestra usuario/contraseña y el estado de la persistencia, y
permite ejecutar acciones. Se abre en cada arranque hasta que elijas la opción
**10. ✓ No volver a mostrar**. Para volver a abrirla:

```sh
bienvenida --force
```

Para que no aparezca más: opción **10. ✓ No volver a mostrar** (crea `~/.config/bienvenida/visto`).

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
reiniciar si no usas persistencia.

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

Con persistencia completa (`/ union`), el perfil elegido se conserva en el
siguiente arranque con la opción Persistencia. También puedes arrancar desde el
menú de GRUB en la opción Mínimo o Estándar.

## 8. STK (herramientas del sistema)

```sh
sudo stk
```

Desde i3: `Win + Shift + p` → `[s] STK` o `[S] STK (sudo)`. También: `Win + t` (tmux), `Win + a` (ranger), `Win + e` (micro).

## 9. Verificar una ISO descargada

```sh
sha256sum -c Deb4me-0.4.2-amd64.iso.sha256
```

## 10. Documentación

- `ATAJOS.md` — chuleta completa (también en `~`).
- `WIFI.md` — diagnóstico, firmware, rfkill y conexión WiFi (también en `~`).
- `docs/CONFIGURACION.md` — archivos, perfiles y comportamiento.
- `docs/ARQUITECTURA.md` — cómo se construye la ISO y cómo replicar la personalización.
