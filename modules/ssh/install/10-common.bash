log_substep 'Configuring SSH...'

ensure_dir "$HOME/.ssh"
chmod 700 "$HOME/.ssh"

ensure_ssh_block "$HOME/.ssh/config" base base.sshconfig
chmod 600 "$HOME/.ssh/config"

symlink config.local.d ~/.ssh/config.local.d
symlink allowed_signers ~/.ssh/allowed_signers
