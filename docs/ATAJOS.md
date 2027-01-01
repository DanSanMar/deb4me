# Atajos de teclado — Debian 13 + i3 + zsh + STK

> Referencia rápida, contrastada con `~/.config/i3/config`, `~/.config/rofi/config.rasi`, `~/.config/ranger/rc.conf` y `~/.config/micro/bindings.json`.
> Para **cómo editar y personalizar** cada programa, ver `~/CONFIGURACION.md`.
> Gestor interactivo con fzf: ejecuta `atajos` (busca, previsualiza, copia y abre la config de cada tecla).

**Convenciones**
- `Win` = tecla Windows/Super (`$mod = Mod4`); `Alt` = `Mod1`.
- Teclado en español (`layout es`): la tecla derecha de `l` es **`ñ`**.
- En i3: `k` = **abajo** y `l` = **arriba** (patrón de i3 girado 90°, no Vim).

---

## Los 12 atajos más usados

| Atajo | Acción |
|---|---|
| `Win + Enter` | Terminal (Alacritty → zsh) |
| `Win + d` | Lanzador de aplicaciones (dmenu) |
| `Win + q` | Cerrar ventana |
| `Win + j / k / l / ñ` | Mover foco: izq / abajo / arriba / der |
| `Win + Shift + Flechas` | Mover ventana |
| `Win + h` / `Win + v` | Dividir horizontal / vertical |
| `Win + 1` … `Win + 0` | Ir a escritorio 1…10 |
| `Win + Shift + 1` … `0` | Enviar ventana a ese escritorio |
| `Win + Tab` | Alternar últimos dos escritorios |
| `Alt + Tab` | Selector de ventanas (rofi) |
| `Win + Shift + c` | Recargar configuración de i3 |
| `Win + Shift + p` → `b` | Menú de sistema / bloquear |

---

## 1. i3 — ventanas, foco y diseño

| Atajo | Acción |
|---|---|
| `Win + Enter` | Abrir terminal |
| `Win + d` | Lanzador dmenu |
| `Win + b` | Abrir el navegador (**Firefox ESR**, **qutebrowser** o el disponible) |
| `Win + a` | Abrir **ranger** en una terminal |
| `Win + g` | Abrir **Thunar**, **PCManFM** o **ranger** según preferencia/disponible |
| `Win + c` | Abrir **deb4me-config-instalacion** (configuración guiada: idioma/teclado, red, STK, atajos, archivos, navegador) |
| `Win + q` | Cerrar ventana activa |
| `Win + Flechas` | Mover foco (izq/abajo/arriba/der) |
| `Win + j / k / l / ñ` | Mover foco (izq / **abajo** / **arriba** / der) |
| `Win + Shift + Flechas` | Mover ventana activa |
| `Win + Shift + j / k / l / ñ` | Mover ventana (izq / abajo / arriba / der) |
| `Win + h` | División horizontal |
| `Win + v` | División vertical |
| `Win + f` | Pantalla completa |
| `Win + w` | Diseño de pestañas |
| `Win + s` | Diseño apilado (*stacking*) |
| `Win + e` | Alternar división h/v |
| `Win + Shift + Espacio` | Ventana flotante ↔ mosaico |
| `Win + Espacio` | Foco entre flotantes y mosaico |
| `Win + Shift + a` | Foco al contenedor padre |
| `Win + r` | Modo redimensionar |

**Ratón:** `Win + arrastrar` mueve ventanas flotantes; arrastrar la barra de título mueve ventanas en mosaico; arrastrar bordes redimensiona.

### Modo redimensionar (`Win + r`)
| Tecla | Acción |
|---|---|
| `←` / `j` | Reducir ancho |
| `→` / `ñ` | Aumentar ancho |
| `↑` / `l` | Reducir alto |
| `↓` / `k` | Aumentar alto |
| `Enter`, `Esc` o `Win + r` | Salir |

### Escritorios
`1: Base` · `2: Doble` · `3: Trio` · `4: Cuadro` · `5: Inco` · `6`…`10`

| Atajo | Acción |
|---|---|
| `Win + 1` … `Win + 9` / `0` | Ir al escritorio (`0` = 10) |
| `Win + Shift + 1` … `0` | Mover ventana a ese escritorio |
| `Win + Tab` | Alternar últimos dos escritorios |
| `Win + Ctrl + ← / →` | Escritorio anterior / siguiente |
| `Win + Ctrl + Shift + ← / →` | Mover ventana al escritorio anterior/siguiente y seguirla |

### Sistema y multimedia
| Atajo | Acción |
|---|---|
| `Win + Shift + p` | Menú: `[b]` bloquear, `[s]` suspender, `[r]` reiniciar, `[p]` apagar, `[c]`onfigurar, `[a]` atajos, `[g]` guías, `[w]` bienvenida, `[f]ondo`, `[n]` red/WiFi (`deb4me-wifi`; `Enter`/`Esc` cancela) |
| `Win + Shift + w` | Gestor de fondo de pantalla (`wallpaper`, selector fzf) |
| `Win + Shift + c` | Recargar config de i3 |
| `Win + Shift + r` | Reiniciar i3 en caliente |
| `Win + Shift + e` | Salir de i3 (con confirmación) |
| `Tecla Subir/Bajar volumen` | `pactl` ±10% (estándar) / `amixer` ±5% (mínimo) |
| `Tecla Silenciar` / `Silenciar micrófono` | Mute de altavoces / micrófono (según perfil) |

---

## 2. rofi y dmenu

| Atajo | Acción |
|---|---|
| `Alt + Tab` | `rofi -show window` (selector de ventanas) |
| `Tab` / `↓` / `Ctrl + n` | Bajar en la lista |
| `Shift + Tab` / `↑` / `Ctrl + p` | Subir en la lista |
| `Enter` | Seleccionar ventana |
| `Esc` / `Ctrl + g` | Cancelar |
| `Shift + →` / `Shift + ←` | Cambiar modo en rofi |
| `Win + d` (dmenu) | Escribir para filtrar, `↑`/`↓`, `Enter` lanzar, `Esc` cancelar |

---

## 3. Terminal (zsh) y tmux

| Atajo / comando | Acción |
|---|---|
| `Tab` | Autocompletado (sin distinguir mayúsculas, menú interactivo) |
| `↑` / `↓` | Historial (sin duplicados consecutivos, compartido) |
| `z <texto>` / `zi` | zoxide: saltar a carpetas frecuentes |
| `reload` | Recargar `~/.zshrc` |
| `wp` | Alias de `wallpaper`: abre el selector de fondo de pantalla |
| `deb4me-wifi` | Conexión y diagnóstico WiFi (rfkill, firmware, redes, nmtui) |
| `t` | Abrir o reenganchar sesión `main` de tmux |
| `ta` / `tn` / `tl` / `tk` | Adjuntar / crear / listar / matar sesión de tmux |
| `Ctrl + r` | Historial inverso (interactivo si se activa fzf, ver `CONFIGURACION.md`) |
| `Ctrl + t` / `Alt + c` | Buscar archivos / carpetas con fzf *(requiere activar bindings)* |

**tmux:** sin `~/.tmux.conf`, el prefijo es `Ctrl + b` (dentro de tmux: `Ctrl+b c` nueva ventana, `Ctrl+b n/p` siguiente/anterior, `Ctrl+b d` desenganchar, `Ctrl+b [` scroll).

---

## 4. ranger (`Win + a`)

| Tecla | Acción |
|---|---|
| `h/j/k/l` o Flechas | Navegar (izq/abajo/arriba/der) |
| `Enter` | Entrar en carpeta / abrir archivo (texto → micro) |
| `i` | Visor de archivo; `Esc` cierra |
| `E` o `F4` | Editar con `$EDITOR` (micro) |
| `gg` / `G` / `J` / `K` | Inicio / final / media página abajo / arriba |
| `Espacio` / `v` | Marcar / marcar todos |
| `yy` / `dd` / `pp` | Copiar / cortar / pegar (`po` sobrescribe) |
| `cw` / `a` | Renombrar / añadir al final del nombre |
| `dD` / `dT` | Borrar (confirma) / papelera |
| `=` | chmod |
| `/` · `n` · `N` | Buscar · siguiente · anterior |
| `:` | Consola (`:mkdir nombre`, `:cd ruta`) |
| `!` o `s` / `S` | Comando shell / abrir `$SHELL` aquí |
| `zh` / `zi` / `zm` | Ocultos / imágenes / ratón |
| `~` | Cambiar vista (*miller* ↔ *multipane*) |
| `Mf` `Mi` `Mm` `Mp` | Línea: nombre / info / fecha / permisos |
| `os` / `om` / `or` | Ordenar por tamaño / fecha / invertir |
| `gh` `ge` `gr` `gv` `gp` | `~` / `/etc` / `/` / `/var` / `/tmp` |
| `Ctrl+n` / `Ctrl+w` / `Tab` | Nueva pestaña / cerrar / cambiar |
| `m`+tecla / `'`+tecla | Guardar / ir a marcador |
| `?` o `F1` / `q` · `Q` | Ayuda / salir · cerrar todas las pestañas |

---

## 5. micro (editor)

| Atajo | Acción |
|---|---|
| `Ctrl + s` / `Ctrl + q` | Guardar / salir |
| `Ctrl + o` / `Ctrl + n` / `Ctrl + w` | Abrir / nuevo / cerrar pestaña |
| `Ctrl + f` | Buscar |
| `Ctrl + z` / `Ctrl + y` | Deshacer / rehacer |
| `Alt + /` o `Ctrl + _` | Comentar/descomentar línea |
| `Ctrl + g` | Ayuda (`help keys` lista todos) |

---

## 6. Navegación en menús TUI (STK / fzf)

| Tecla | Acción |
|---|---|
| `↑` / `↓` o `Ctrl + k` / `Ctrl + j` | Moverse por el menú |
| `Enter` | Confirmar / ejecutar |
| `Esc` | Volver al nivel anterior / cancelar |
| `Tab` | Autocompletar en consolas ranger/fzf |

---

### Secuencia de ejemplo
`Win+Enter` (terminal) → `Win+h` (dividir) → `Win+a` (ranger) → `E` (micro) → `Ctrl+q` → `q` → `Win+Shift+2` (enviar terminal a «2: Doble») → `Win+1` (volver a «1: Base») → `Win+Shift+p`, `b` (bloquear).
