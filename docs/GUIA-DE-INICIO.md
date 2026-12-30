# Deb4me — Guía de inicio (primeros 10 minutos)

## 1. Arrancar

El menú de arranque tiene 4 opciones, en este orden:

| Opción | Parámetro | Para qué sirve |
|---|---|---|
| **1. Probar Deb4me — Estándar liviano** | `deb4me.profile=estandar` | Arranca la ISO sin instalar (Alacritty + PulseAudio + NetworkManager) |
| **2. Probar Deb4me — Mínimo** | `deb4me.profile=minimo` | Arranca la ISO sin instalar en equipos antiguos (xterm + ALSA) |
| **3. Instalar Deb4me en el disco** | `deb4me.install=1` | Abre el asistente de instalación de texto al iniciar sesión |
| **4. Persistencia** | `... persistence` | Guarda los cambios de la sesión viva en el USB |

Las opciones 1, 2 y 4 **no tocan el disco**: solo arrancan la ISO viva. La única
opción que instala es la **3**.

Teclado por defecto: español (`es`, pc105). Para otro idioma añade `deb4me.kbd=us` en la línea de arranque.

El usuario `deb4me` entra automáticamente en i3 con zsh a través de la sesión
propia `deb4me-session`.

### Instalar en el disco

Si eliges **3. Instalar Deb4me en el disco**, al iniciar sesión se abre
automáticamente el asistente `sudo deb4me-instalar`. Pregunta antes de tocar el
disco:

1. Idioma y teclado (español, inglés, francés, alemán, portugués u otro).
2. Red / WiFi (si ya hay Internet, permite omitirlo).
3. Perfil (`estandar` o `minimo`).
4. Navegador: Firefox ESR, qutebrowser o ninguno.
5. Gestor de archivos: Thunar, PCManFM o ranger (ya incluido).
6. Barra de estado: básica (`i3bar + i3status`) o mejorada (`i3bar + i3blocks`).
7. Disco destino (omite el medio de arranque vivo).
8. Usuario y contraseña (por defecto propone `deb4me`).
9. Confirmación escribiendo `YES`.

Después particiona GPT (BIOS Boot 1 MB + EFI 512 MB + raíz ext4), ejecuta
`debootstrap` de Debian 13, instala los paquetes del perfil, crea el usuario y
configura LightDM (autologin + sesión `deb4me`) y GRUB para BIOS y UEFI.

El home del usuario instalado **no queda vacío**: ya contiene `ATAJOS.md`,
`GUIA-DE-INICIO.md`, la carpeta `STK/` y los accesos `bin/atajos` y `bin/stk`.
Los archivos de configuración son dotfiles (`~/.config/i3/config`, `~/.zshrc`,
etc.), así que no se ven con un `ls` normal; usa `ls -a`. En el **primer inicio
del sistema instalado** se abre solo `deb4me-config-instalacion` para terminar
de ajustar idioma, red, STK, atajos, gestor de archivos y navegador.

### Si algo falla (diagnóstico)

El instalador no se cierra sin explicar el fallo: muestra la **etapa** en curso,
la **línea**, el **comando** y el **código de salida**, y guarda todo el registro
(incluido `debootstrap`, `apt` y el chroot) en:

```sh
sudo less /var/log/deb4me-instalar.log
```

Si el fallo ocurre dentro del chroot, también se conserva el script que se
ejecutó en `/var/log/deb4me-instalar.log.chroot.sh`. La variable `DEB4ME_LOG`
permite elegir otro archivo de registro.

Los configuradores del sistema instalado registran sus avisos y errores en
`~/.local/state/deb4me/configuracion.log` (asistente inicial) y
`~/.local/state/deb4me/gestion.log` (`deb4me-configurar`). Al fallar, la
terminal de `deb4me-session` se queda abierta indicando dónde mirar antes de
cerrarse.

## 2. La guía interactiva

Al primer arranque se abre **`bienvenida`**, una guía con fzf que explica los pasos esenciales y permite ejecutarlos. Para volver a abrirla:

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
| `Win + b` | Navegador: Firefox ESR, qutebrowser o el disponible |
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

## 4. Configuración inicial y red / WiFi sin applet

Deb4me no arranca `nm-applet` ni tiene botón de WiFi en la barra: **todo se hace por teclado**. En el sistema instalado, la primera vez que entras se abre automáticamente **`deb4me-config-instalacion`** con este menú:

1. **Idioma y teclado** — deja el layout en `/etc/default/keyboard` y el locale en `/etc/default/locale`.
2. **Red / WiFi** — lista redes con `nmcli` + fzf, pide la contraseña y verifica con `ping`.
3. **Instalar / copiar STK** — activa la copia editable `~/STK` y ajusta `STK_DIR`/`PATH` (ya viene copiada por el instalador).
4. **Atajos y alias** — asegura `~/bin/atajos`, `~/ATAJOS.md` y `~/.config/atajos/custom.md` (ya vienen preparados) y añade el alias `atajos` en `.zshrc` y `.bashrc`.
5. **Gestor de archivos** — Thunar o PCManFM (opcionales, los instala si faltan) o ranger (ya incluido).
6. **Navegador** — Firefox ESR o qutebrowser (opcionales, los instala si faltan).
7. **Fondos de pantalla** — elige un fondo del pack Deb4me (o de tus imágenes), añade imágenes propias indicando su ruta y reaplica el último fondo.
8. **Terminar** — crea `~/.config/deb4me/configurado` para no volver a abrirse sola.

### Fondos de pantalla e imágenes propias

El pack incluido trae `deb4me0_debian_crimson_fold.jpg` y `deb4me1.jpg`…`deb4me5.jpg` en `~/Imágenes/wallpapers`. Desde terminal:

```sh
wp                              # selector fzf (también `wallpaper`)
wp --add ~/Descargas/mi_fondo.jpg
wp --add ~/Descargas/fondos     # copia todas las imágenes compatibles
wp --list                       # ver la galería disponible
wp --set mi_fondo.jpg           # aplicar directamente
```

Al añadir imágenes se copian a `~/Imágenes/wallpapers` sin sobrescribir las existentes y aparecen junto al pack Deb4me en `wp`. La elección y el modo (`fill`/`stretch`/`center`) se guardan y se restauran al iniciar sesión. También puedes gestionarlo desde la opción **7** de `deb4me-config-instalacion` o con `Win+Shift+w`.

También puedes abrirla cuando quieras con `Win + c`, o usar el gestor de configuración alternativo (WiFi primero y reparación):

```sh
deb4me-config-instalacion          # configuración guiada completa
deb4me-config-instalacion --estado # ¿pendiente o completada?
deb4me-configurar                  # WiFi primero, reparar instalación, perfil, guías
deb4me-configurar --wifi           # ir directo al WiFi
deb4me-configurar --estado         # ver red, perfil y herramientas
```

Si el sistema instalado quedó incompleto, la **opción 2 «Completar o reparar instalación»** de `deb4me-configurar` instala todos los paquetes de Deb4me y reaplica la configuración sin formatear ni tocar Samba:

```sh
sudo deb4me-replicar --paquetes
```

Comandos manuales equivalentes:

```sh
nmtui                       # interfaz de texto interactiva
nmcli device wifi list
sudo nmcli dev wifi connect "SSID" password "CLAVE"
nmcli dev status
```

## 5. Editor y shell

- **micro** es el editor por defecto (`EDITOR=micro`, `VISUAL=micro`); también está disponible desde Ranger con `e`.
- **zsh** sin Oh My Zsh: bloque de opciones *shell4me*, autocompletado insensible a mayúsculas con menú selectivo, historial de 50 000 entradas, `zoxide` (`z <carpeta>`), alias `ls`/`ll`/`cat`/`tree` y `reload`.
- **Starship** muestra el prompt; configuración en `~/.config/starship.toml`.

## 6. Cambiar de perfil

```sh
deb4me-perfil            # menú fzf
deb4me-perfil minimo
deb4me-perfil estandar
```

Requiere `sudo`. Después cierra sesión y vuelve a entrar (o `Win+Shift+r` para reiniciar i3).

## 7. STK: gestor general del sistema

STK v7.1.x va **sin parchear** en `/usr/local/share/deb4me/stk` y se lanza a través de un wrapper:

```sh
sudo stk
```

El wrapper ofrece además un menú «Entorno» con atajos, guías, perfil y replicación. En i3 también está en `Win+Shift+p`.

## 8. Navegador, gestor de archivos y barra (opcionales)

Por defecto **no se incluyen en el ISO** Firefox ESR, qutebrowser, Thunar ni PCManFM para mantenerlo liviano. El instalador y `deb4me-config-instalacion` permiten elegirlos e instalarlos; también bajo demanda (sin reconstruir el ISO):

```sh
deb4me-extras     # menú fzf: Thunar, PCManFM, Firefox ESR, qutebrowser, i3blocks, polybar, Geany
# o directamente:
sudo apt install thunar pcmanfm firefox-esr qutebrowser i3blocks polybar
```

`Win + g` abre Thunar o PCManFM (según `~/.config/deb4me/archivos` y lo instalado) y, si no hay ninguno, ranger. `Win + b` abre Firefox ESR o qutebrowser (según `~/.config/deb4me/navegador` y lo instalado).

### Barra de estado

La base es **i3bar + i3status** y siempre queda disponible como respaldo. En el instalador se puede elegir la mejora **i3blocks**, que mantiene `i3bar` y añade módulos de perfil, teclado, red (`nmcli`), disco, memoria y hora. La preferencia se guarda en `~/.config/deb4me/barra` y se cambia con:

```sh
deb4me-barra show              # base, i3blocks o polybar
deb4me-barra set base          # i3bar + i3status
deb4me-barra set i3blocks      # requiere el paquete i3blocks
deb4me-barra set polybar       # barra superior extra; requiere polybar
```

`polybar` está disponible como extra en `deb4me-extras`; se usa como barra superior complementaria dejando `i3bar` abajo como respaldo. Si falta el binario o la configuración, `deb4me-barra` cae automáticamente a `i3status`.

## 9. Siguientes pasos

- `deb4me-guias` — abre las guías del sistema con fzf.
- `ATAJOS.md` — chuleta completa de 81 atajos.
- `docs/CONFIGURACION.md` — cómo está organizada la configuración.
- `docs/ARQUITECTURA.md` — cómo se construye la ISO y cómo replicarla.
