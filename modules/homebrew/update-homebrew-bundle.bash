log_step 'Updating Homebrew Bundle...'

brew bundle dump    --global --force --verbose
brew_bundle_install                  --verbose
brew bundle cleanup --global --force --verbose
