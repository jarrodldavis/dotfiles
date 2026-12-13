log_substep 'Linking Dev Container agent state directories...'

if [[ ! -d /vscode-state ]]; then
    log_warning 'VS Code state directory does not exist'
else
    for agent in claude codex; do
        sudo mkdir -pv "/vscode-state/.$agent"
        sudo chown -v "$(id -u):$(id -g)" "/vscode-state/.$agent"
        ln -sfnTv "/vscode-state/.$agent" "$HOME/.$agent"
    done
fi
