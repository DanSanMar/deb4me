# Deb4me — Guía WiFi y red

Deb4me no usa `nm-applet` ni iconos de red en la barra: la red se diagnostica y
se conecta desde la terminal, con `deb4me-wifi`, `nmcli`, `nmtui` o `iw`.

> En una máquina virtual el WiFi suele «funcionar» porque el hipervisor ofrece
> una red virtual o comparte el adaptador del anfitrión. En un PC real el
> sistema necesita **driver + firmware** para crear la interfaz `wlan*`/`wlp*`
> y, además, que la radio no esté bloqueada por `rfkill` o el interruptor.

## 1. Diagnóstico rápido

```sh
deb4me-wifi --estado        # resumen: NetworkManager, radio, rfkill, interfaces
deb4me-wifi --diagnostico   # completo: rfkill, iw, lspci/lsusb, firmware, dmesg
deb4me-wifi                 # asistente: conectar, diagnóstico, activar radio, nmtui
```

También desde la bienvenida (**opción 4. Red y WiFi**), desde `Win + c`
(configuración guiada) y desde `Win + Shift + p` → `[n] red`.

### Qué significa cada síntoma

| Síntoma | Causa habitual | Solución |
|---|---|---|
| `No se detecta ninguna interfaz WiFi` | Falta firmware o driver; adaptador desconectado | Revisa `sudo dmesg \| grep -i firmware`; instala firmware; `lsusb`/`lspci` |
| `rfkill: BLOQUEADO` / `Soft blocked: yes` | Radio apagada por software (avión, tecla Fn) | `sudo rfkill unblock all` y `deb4me-wifi --activar` |
| `Hard blocked: yes` | Interruptor físico o ajuste de BIOS | Actívalo físicamente o en la BIOS/UEFI |
| Interfaz visible pero no lista redes | NetworkManager parado, interfaz no gestionada o driver sin cargar | `sudo systemctl restart NetworkManager`; `sudo nmcli device set wlp3s0 managed yes` |
| Lista redes pero no conecta | Contraseña incorrecta, WPA3, red oculta o señal baja | Prueba con `deb4me-wifi --conectar` o `nmtui`; acerca al router |
| Conectado pero sin Internet | DNS/router o red sin salida | `ping -c2 1.1.1.1`, `cat /etc/resolv.conf`, revisa el router |

## 2. Firmware WiFi (la causa más frecuente en PC real)

Deb4me incluye en la ISO el firmware no libre de las tarjetas WiFi más comunes
(área `non-free-firmware` de Debian 13):

`firmware-iwlwifi`, `firmware-realtek`, `firmware-atheros`,
`firmware-brcm80211`, `firmware-mediatek`, `firmware-libertas`,
`firmware-ti-connectivity`, `firmware-ipw2x00`, `firmware-linux-free` y
`wireless-regdb`.

También incluye `rfkill`, `iw`, `pciutils` (`lspci`) y `usbutils` (`lsusb`)
para diagnosticar.

Comprueba qué hardware tienes:

```sh
lspci -nnk | grep -iA3 -E 'network controller|wireless'
lsusb
ip -brief link
sudo dmesg | grep -iE 'firmware|iwlwifi|rtw|ath|brcm|mt76'
```

Si en la ISO no aparece ninguna interfaz WiFi pero `lspci`/`lsusb` sí muestra
la tarjeta:

1. Ejecuta `deb4me-wifi --diagnostico` y mira los mensajes de firmware/driver.
2. En la ISO el firmware ya viene instalado: si falta, puede ser un chip muy
   nuevo o un firmware fuera de los paquetes incluidos.
3. En una Debian ya instalada o replicada con Deb4me, asegúrate de tener el
   área `non-free-firmware` en `/etc/apt/sources.list` (o `.d/sources`) y:

```sh
sudo apt update
sudo apt install firmware-iwlwifi firmware-realtek firmware-atheros \
  firmware-brcm80211 firmware-mediatek firmware-libertas \
  firmware-ti-connectivity firmware-ipw2x00 wireless-regdb rfkill iw pciutils usbutils
sudo modprobe -r iwlwifi && sudo modprobe iwlwifi   # ejemplo Intel; o reinicia
```

En `replicar.sh --paquetes`, la lista `paquetes-sistema/base.list` ya incluye
esos paquetes.

## 3. Activar la radio y desbloquear rfkill

```sh
rfkill list
sudo rfkill unblock all
sudo nmcli radio wifi on
sudo systemctl enable --now NetworkManager
```

O de una vez:

```sh
deb4me-wifi --activar
```

Si `rfkill list` muestra `Hard blocked: yes`, es el interruptor físico del
portátil o una opción de BIOS/UEFI: el software no puede desbloquearlo.

## 4. Conectar a una red

### Asistente de Deb4me (recomendado)

```sh
deb4me-wifi
# o directamente:
deb4me-wifi --conectar
deb4me-wifi --conectar "NOMBRE_RED"
```

- Lista las redes, permite filtrar con `fzf`, pide la contraseña sin mostrarla
  y verifica la conexión. Los SSID con espacios, acentos, barras o dos puntos se
  pasan literalmente a NetworkManager (no se recortan ni se interpretan).
- Para una **red oculta**, escribe su SSID en el buscador o elige la opción de
  SSID manual.
- Redes abiertas: se conecta sin contraseña.
- Se guarda la conexión en NetworkManager. Con persistencia completa
  (`/ union`) la contraseña WiFi y la conexión sobreviven al reinicio; sin
  persistencia tendrás que conectar de nuevo en cada arranque.

### Comandos manuales con nmcli

```sh
nmcli device wifi list
nmcli --ask device wifi connect "NOMBRE_RED"
# o indicando interfaz y contraseña (sin dejarla en el historial si empiezas con espacio):
nmcli --ask device wifi connect "NOMBRE_RED" ifname wlan0
nmcli device status
nmcli connection show
```

Si `deb4me-wifi` muestra un error al conectar, revisa el mensaje de `nmcli`,
prueba el mismo SSID con `nmcli ... --ask` y, si persiste, usa `nmtui` o
`deb4me-wifi --diagnostico`.

Para red oculta:

```sh
nmcli --ask device wifi connect "MI_RED_OCULTA" hidden yes
```

### Interfaz de texto (nmtui)

```sh
nmtui
```

Elige **Activar una conexión** o **Conectar a una red WiFi**.

### Verificar Internet

```sh
nmcli -f DEVICE,TYPE,STATE,CONNECTION device status
ping -c 2 1.1.1.1
ping -c 2 deb.debian.org
cat /etc/resolv.conf
```

Si hay conexión WiFi pero no hay Internet: prueba `ping 1.1.1.1` (si responde,
es DNS) y revisa el router o la configuración de la red.

## 5. Red por cable

Si no hay WiFi o está bloqueada, conecta un cable Ethernet. NetworkManager la
activa automáticamente; compruébalo con:

```sh
nmcli device status
ip -brief addr
```

## 6. Consejos para PC real y persistencia

- Arranca primero con **1. Probar Deb4me — Mínimo** y ejecuta
  `deb4me-wifi --diagnostico` antes de tocar nada.
- Si la radio está bloqueada, `deb4me-wifi --activar` puede pedir `sudo`; en la
  ISO live `sudo` funciona sin contraseña para el usuario `deb4me`.
- No escribas contraseñas WiFi en archivos del repositorio ni las pegues en
  capturas/logs. NetworkManager las guarda en
  `/etc/NetworkManager/system-connections/` (permisos de root), que la auditoría
  de la ISO excluye del squashfs.
- Para conservar la conexión WiFi y la contraseña entre reinicios, usa
  persistencia completa `/ union` (ver `~/GUIA-DE-INICIO.md`, sección
  «Persistencia en USB»).
- Si el WiFi funciona en una VM pero no en el PC real, revisa en este orden:
  firmware (`dmesg`), `rfkill`/interruptor físico, módulo del kernel y modelo
  exacto de la tarjeta (`lspci -nn` / `lsusb`).
- Guía de inicio general: `~/GUIA-DE-INICIO.md`.
