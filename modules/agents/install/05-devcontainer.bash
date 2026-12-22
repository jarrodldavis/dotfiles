log_substep 'Linking Dev Container agent state directories...'

if [[ ! -d /vscode-state ]]; then
    log_warning 'VS Code state directory does not exist'
else
    # shellcheck source=modules/agents/directories.bash
    source "$module_dir/directories.bash"
    for dir in "$CLAUDE_CONFIG_DIR" "$CODEX_HOME" "$CRUSH_GLOBAL_DATA"; do
        sudo mkdir -pv "/vscode-state/$dir"
        sudo chown -v "$(id -u):$(id -g)" "/vscode-state/$dir"
        ln -sfnTv "/vscode-state/$dir" "$HOME/$dir"
    done
fi
