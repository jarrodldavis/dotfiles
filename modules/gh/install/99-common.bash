symlink config.yml ~/.config/gh/config.yml
# copy hosts config since it can contain auth tokens
if [[ ! -e ~/.config/gh/hosts.yml ]]; then
    copy hosts.yml ~/.config/gh/hosts.yml
fi

if ! command -v gh >/dev/null 2>&1; then
    log_warning 'GitHub CLI is not installed.'
    exit 0
fi

log_info 'GitHub CLI Authentication status:'
if ! gh auth status; then
    log_warning 'GitHub CLI is not authenticated, skipping extension and skill installation.'
    exit 0
fi

log_substep 'Installing GitHub CLI extensions...'
for extension in "$module_dir"/extensions/*; do
    symlink "$extension" "$HOME/.local/share/gh/extensions/$(basename "$extension")"
done

extensions=(
    github/gh-pr-artifact
    github/gh-stack
    jarrodldavis/gh-cd
)

for extension in "${extensions[@]}"; do
    gh extension install "$extension"
done

gh extension upgrade --all

log_substep 'Installing agent skills...'
agents=(
    claude-code
    codex
    crush
    github-copilot
)

skills=(
    github/gh-pr-artifact
    github/gh-stack
    google/elephant-goldfish-model
    mattpocock/skills
)

for agent in "${agents[@]}"; do
    for skill in "${skills[@]}"; do
        gh skill install --all --scope user --force --agent "$agent" "$skill"
    done
done
