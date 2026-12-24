log_step 'Updating Homebrew Bundle...'

bash "$module_dir/sync-gcc-shim.bash"

brew bundle dump    --global --force --verbose --no-tap
brew bundle install --global --force --verbose
brew bundle cleanup --global --force --verbose
