log_substep 'Configuring common Bash settings...'

symlink inputrc ~/.inputrc

ensure_shell_block "$HOME/.bash_profile" profile profile.bash
ensure_shell_block "$HOME/.bashrc" rc rc.bash
