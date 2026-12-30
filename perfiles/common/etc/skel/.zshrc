# Deb4me — zsh sin Oh My Zsh (bloque shell4me + starship)

# === INICIO BLOQUE PERSONALIZADO SHELL4ME ===
setopt autocd 2>/dev/null || true
setopt correct 2>/dev/null || true
setopt correctall 2>/dev/null || true
unsetopt globdots 2>/dev/null || true
unsetopt extendedglob 2>/dev/null || true
setopt histignoredups 2>/dev/null || true
setopt histfindnodups 2>/dev/null || true
setopt sharehistory 2>/dev/null || true
setopt bgnice 2>/dev/null || true
setopt nonomatch 2>/dev/null || true
# === FIN BLOQUE PERSONALIZADO SHELL4ME ===

# === AUTOCOMPLETADO ===
autoload -Uz compinit && compinit
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' menu select
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

# === HISTORIAL ===
HISTFILE=~/.zsh_history
HISTSIZE=50000
SAVEHIST=50000
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_ALL_DUPS
setopt SHARE_HISTORY

# === HERRAMIENTAS ===
command -v zoxide &>/dev/null && eval "$(zoxide init zsh)"
[ -f /usr/share/doc/fzf/examples/key-bindings.zsh ] && source /usr/share/doc/fzf/examples/key-bindings.zsh
[ -f /usr/share/doc/fzf/examples/completion.zsh ] && source /usr/share/doc/fzf/examples/completion.zsh
[ -f /usr/share/fzf/key-bindings.zsh ] && source /usr/share/fzf/key-bindings.zsh
[ -f /usr/share/fzf/completion.zsh ] && source /usr/share/fzf/completion.zsh

# === ALIASES SHELL4ME ===
if command -v batcat &>/dev/null && ! command -v bat &>/dev/null; then alias bat="batcat"; fi
if command -v exa &>/dev/null && ! command -v eza &>/dev/null; then alias eza="exa"; fi
if command -v eza &>/dev/null; then
    alias ls="eza --icons --group-directories-first" 2>/dev/null || true
    alias ll="eza -la --icons --group-directories-first" 2>/dev/null || true
    alias tree="eza --tree --icons" 2>/dev/null || true
fi
if command -v bat &>/dev/null || command -v batcat &>/dev/null; then
    alias cat="bat --paging=never" 2>/dev/null || true
fi
alias grep="grep --color=auto" 2>/dev/null || true
alias t="[ -z \"\$TMUX\" ] && (tmux attach -t main 2>/dev/null || tmux new -s main) || echo 'Ya estás dentro de Tmux'"
alias ta="tmux attach -t"
alias tn="tmux new -s"
alias tl="tmux ls"
alias tk="tmux kill-session -t"
alias ..="cd .."
alias ...="cd ../.."
alias reload="source ~/.zshrc"
alias wp="wallpaper"

# === ENTORNO ===
export PATH="$HOME/.local/bin:$HOME/bin:$PATH"
export EDITOR="micro"
export VISUAL="micro"
export STK_DIR="/usr/local/share/deb4me/stk"

# === PROMPT STARSHIP ===
command -v starship &>/dev/null && eval "$(starship init zsh)"
