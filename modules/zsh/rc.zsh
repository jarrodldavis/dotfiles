if [[ -x "/home/linuxbrew/.linuxbrew/bin/brew" ]]; then
    eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv zsh)"
fi

autoload -Uz compinit
compinit

unsetopt NOMATCH

export EDITOR="vim"

if [[ "$VSCODE_INJECTION" = "1" ]]; then
    export EDITOR="code --wait"
fi

bindkey -v
bindkey -M viins '^?' backward-delete-char
bindkey -M viins '^H' backward-delete-char

if command -v gh >/dev/null 2>&1; then
    if GH_TOKEN=0 gh extension list | grep -q 'gh cd'; then
        eval "$(GH_TOKEN=0 gh extension exec cd init zsh)"
    fi
fi
