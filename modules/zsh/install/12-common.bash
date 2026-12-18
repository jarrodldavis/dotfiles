log_substep 'Injecting Zsh configuration blocks...'

ensure_shell_block "$HOME/.zshenv"   env     env.zsh
ensure_shell_block "$HOME/.zprofile" profile profile.zsh
ensure_shell_block "$HOME/.zshrc"    rc      rc.zsh
