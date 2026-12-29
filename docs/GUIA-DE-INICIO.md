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

1. Idioma y teclado.
2. Red / WiFi (si ya hay Internet, permite omitirlo).
3. Perfil (`estandar` o `minimo`).
4. Disco destino (omite el medio de arranque vivo).
5. Usuario y contraseña (por defecto propone `deb4me`).
6. Confirmación escribiendo `YES`.

Después particiona GPT (BIOS Boot 1 MB + EFI 512 MB + raíz ext4), ejecuta
`debootstrap` de Debian 13, instala los paquetes del perfil, crea el usuario y
configura LightDM (autologin + sesión `deb4me`) y GRUB para BIOS y UEFI.

El home del usuario instalado **no queda vacío**: ya contiene `ATAJOS.md`,
`GUIA-DE-INICIO.md`, la carpeta `STK/` y los accesos `bin/atajos` y `bin/stk`.
Los archivos de configuración son dotfiles (`~/.config/i3/config`, `~/.zshrc`,
etc.), así que no se ven con un `ls` normal; usa `ls -a`. En el **primer inicio
del sistema instalado** se abre solo `deb4me-config-instalacion` para terminar
de ajustar idioma, red, STK, atajos y el gestor de archivos.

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
| `Win + g` | Thunar si se instaló (opcional), si no ranger |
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
5. **Gestor de archivos** — Thunar (opcional, lo instala si falta) o ranger (ya incluido).
6. **Terminar** — crea `~/.config/deb4me/configurado` para no volver a abrirse sola.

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

## 8. Gestor de archivos gráfico (opcional)

Por defecto **no se instala Thunar** para mantener el ISO liviano. `Win + g` abre Thunar si está instalado y, si no, abre ranger en la terminal. Para añadirlo bajo demanda (sin reconstruir el ISO):

```sh
deb4me-extras     # menú fzf: Thunar, Firefox, Geany
# o directamente:
sudo apt install thunar
```

## 9. Siguientes pasos

- `deb4me-guias` — abre las guías del sistema con fzf.
- `ATAJOS.md` — chuleta completa de 81 atajos.
- `docs/CONFIGURACION.md` — cómo está organizada la configuración.
- `docs/ARQUITECTURA.md` — cómo se construye la ISO y cómo replicarla.
