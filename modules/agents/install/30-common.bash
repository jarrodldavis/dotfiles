# shellcheck source=modules/agents/directories.bash
source "$module_dir/directories.bash"

log_substep "Configuring Claude..."
symlink AGENTS.md "$CLAUDE_CONFIG_DIR/CLAUDE.md"
symlink claude/settings.json "$CLAUDE_CONFIG_DIR/settings.json"

log_substep "Configuring Codex..."
symlink AGENTS.md "$CODEX_HOME/AGENTS.md"

log_substep "Configuring Copilot..."
symlink AGENTS.md "$COPILOT_HOME/copilot-instructions.md"
symlink copilot/settings.json "$COPILOT_HOME/settings.json"

log_substep "Configuring Crush..."
symlink AGENTS.md "$CRUSH_GLOBAL_CONFIG/AGENTS.md"
symlink crush/crushrc "$CRUSH_GLOBAL_CONFIG/.crushrc"
