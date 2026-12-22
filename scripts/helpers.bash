set -Eeuo pipefail

export DOTFILES_HELPERS_ONLY=1
# shellcheck source=install.bash
source ~/.dotfiles/install.bash

# Module scripts can address their files relative to the module directory.
if module_script=$(realpath "$0" 2>/dev/null); then
    if [[ "$module_script" == */modules/*/install/*.bash ]]; then
        module_dir="${module_script%/install/*}"
    elif [[ "$module_script" == */modules/*/*.bash ]]; then
        module_dir="${module_script%/*}"
    fi
fi

export BAT_STYLE="-grid"
export BAT_PAGING="never"
export GIT_CONFIG_PARAMETERS="'delta.paging'='never' 'delta.width'='variable' 'delta.side-by-side'='false'"
export SYSTEMD_PAGER=

resolve_install_targets() {
    local func="$1"
    local -a targets=(common)

    if [[ "$(uname)" == "Darwin" ]]; then
        targets+=(macos)
    else
        if [[ -f /etc/os-release ]]; then
            # shellcheck source=/dev/null
            source /etc/os-release
        fi

        targets+=(linux)

        if [[ "${ID:-}" == "fedora" && "${VARIANT_ID:-}" == "coreos" ]]; then
            targets+=(coreos)
        fi

        if [[ "${ID:-}" == "bazzite" ]]; then
            targets+=(bazzite)
        fi

        if [[ "${REMOTE_CONTAINERS:-}" == "true" ]]; then
            targets+=(devcontainer)
        fi

        if [[ "${CODESPACES:-}" == "true" ]]; then
            targets+=(codespaces)
        fi
    fi

    "$func" "${targets[@]}"
}

ensure_dir() {
    local dir="$1"
    mkdir -vp "$dir"
}

get_link_paths() {
    local from_check
    case $# in
        1)
            to="$HOME/.$1"
            ;;
        2)
            to=$2
            ;;
        *)
            log_fatal 'Too many arguments.'
            ;;
    esac

    case $1 in
        /*|./*|../*) from=$1 ;;
        *)
            if [[ -z "${module_dir:-}" ]]; then
                log_fatal "Module-relative source without module directory: $1"
            fi
            from="$module_dir/$1"
            ;;
    esac

    case "$from" in
        /*) from_check="$from" ;;
        *)  from_check="$(dirname "$to")/$from" ;;
    esac

    if [[ ! -e "$from_check" ]]; then
        log_fatal "Source file does not exist: $from_check"
    fi
}

symlink() {
    get_link_paths "$@"
    ensure_dir "$(dirname "$to")"
    ln -vnfs "$from" "$to"
}

hardlink() {
    get_link_paths "$@"
    ensure_dir "$(dirname "$to")"
    ln -vnf "$from" "$to"
}

copy() {
    get_link_paths "$@"
    ensure_dir "$(dirname "$to")"
    cp -vf "$from" "$to"
}

install_with_mode() {
    local mode from to

    mode="$1"
    case "$mode" in
        ''|*[!0-7]*)
            log_fatal "Invalid mode: $mode"
            ;;
    esac

    shift
    get_link_paths "$@"

    sudo install --debug -D -o root -g root -m "$mode" "$from" "$to"
}

install_config() {
    install_with_mode 0644 "$@"
}

install_executable() {
    install_with_mode 0755 "$@"
}

install_secret() {
    install_with_mode 0600 "$@"
}

install_readonly_secret() {
    install_with_mode 0440 "$@"
}

run_systemctl() {
    local scope="$1"
    shift

    case "$scope" in
        user) systemctl --user --verbose "$@" ;;
        system) sudo systemctl --verbose "$@" ;;
        *) log_fatal "Invalid systemd scope: $scope" ;;
    esac
}

systemd_reload() {
    run_systemctl "$1" daemon-reload
}

# Enable reloads the manager before any requested start.
systemd_enable() {
    local scope="$1"
    shift
    run_systemctl "$scope" enable --now "$@"
}

systemd_start() {
    local scope="$1"
    shift
    run_systemctl "$scope" start "$@"
}

systemd_restart() {
    local scope="$1"
    shift
    run_systemctl "$scope" restart "$@"
}

ensure_managed_block() {
  local file="$1"
  local name="$2"
  local body="$3"

  local begin="# >>> dotfiles:${name} >>>"
  local end="# <<< dotfiles:${name} <<<"

  local block="${begin}
${body}
${end}"

  mkdir -p "$(dirname -- "$file")"
  touch "$file"

  local tmp="${file}.tmp.$$"
  local in_block=0
  local found=0
  local line

  while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ "$line" == "$begin" ]]; then
      found=1
      in_block=1
      printf '%s\n' "$block" >> "$tmp"
      continue
    fi

    if (( in_block )); then
      if [[ "$line" == "$end" ]]; then
        in_block=0
      fi
      continue
    fi

    printf '%s\n' "$line" >> "$tmp"
  done < "$file"

  if (( ! found )); then
    {
      printf '\n'
      printf '%s\n' "$block"
    } >> "$tmp"
  fi

  mv "$tmp" "$file"
}

ensure_shell_block() {
    local name="$2"
    local from to
    get_link_paths "$3" "$1"

    local body="[[ -r \"${from}\" ]] && source \"${from}\""

    ensure_managed_block "$to" "$name" "$body"
}

ensure_ssh_block() {
    local name="$2"
    local from to
    get_link_paths "$3" "$1"

    local body="Host *
  Include \"${from}\""

    ensure_managed_block "$to" "$name" "$body"
}

create_distrobox() {
    local name="$1" create_distrobox=0 fedora_version container_version

    # shellcheck source=/dev/null
    fedora_version="$(source /etc/os-release && echo "$VERSION_ID")"

    if podman container exists "$name"; then
        container_version=$(
            # shellcheck disable=SC2016
            distrobox enter "$name" -- sh -c '
                . /etc/os-release
                printf "%s" "$VERSION_ID"
            '
        )

        if [[ "$container_version" != "$fedora_version" ]]; then
            log_substep "Recreating Distrobox container: Fedora $container_version -> $fedora_version..."
            distrobox rm -f "$name"
            create_distrobox=1
        fi
    else
        log_substep "Creating Distrobox container..."
        create_distrobox=1
    fi

    if (( create_distrobox )); then
        # `set +x` in `--pre-init-hooks` is a workaround for the verbose logging
        # that results in `distrobox create` stalling during nvidia integration.
        # https://github.com/89luca89/distrobox/issues/1589#issuecomment-6460085750

        distrobox create \
            --yes \
            --pull \
            --name "$name" \
            --image "registry.fedoraproject.org/fedora:$fedora_version" \
            --nvidia \
            --pre-init-hooks "set +x"
    fi

    log_substep "Starting Distrobox container..."
    distrobox enter "$name" -- bash -lc 'true'
}

wait_while() {
    local message=$1
    local attempts=$2
    local interval=$3
    shift 3

    printf '%s' "$message"

    local attempt=0
    while "$@" >/dev/null; do
        if (( attempt++ >= attempts )); then
            printf ' ❌\n'
            return 1
        fi

        sleep "$interval"
        if (( attempt == 1 )); then
            printf ' '
        fi
        printf '.'
    done

    printf ' ✅\n'
}

brew_bundle_install() (
    if ! command -v gcc clang >/dev/null; then
        log_warning "Creating temporary GCC shim..."

        local shim
        shim="$(brew --prefix)/bin/gcc"

        # Homebrew requires a compiler even for precompiled, unbottled formulae.
        set -C
        cat > "$shim" <<'EOF' || exit 1
#!/bin/sh
if [ "$1" = --version ]; then
    echo 'gcc (Homebrew shim) 14.0.0'
    exit 0
fi
echo "Unexpected gcc invocation: $*" >&2
exit 1
EOF
        trap 'rm -f -- "$shim"' EXIT
        chmod 700 "$shim"
    fi

    brew bundle install --global --verbose "$@"
)
