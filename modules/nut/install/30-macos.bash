check_sudo

USER=$(id -un)
GROUP=$(id -gn)

HA_PASSWORD=$(openssl rand -hex 24)
UPSMON_PASSWORD="$(openssl rand -hex 24)"

BREW_PREFIX="$(brew --prefix)"
CONFIG_DIR="$BREW_PREFIX/etc/nut"
LOG_DIR="$BREW_PREFIX/var/log"
RUN_DIR="$BREW_PREFIX/var/run"
STATE_DIR="$BREW_PREFIX/var/state/ups"

install_config() {
    case "$1" in
        /*) from="$1" ;;
        *) from="$module_dir/$1" ;;
    esac
    to="$2"

    cat "$from" | \
        sed \
        -e "s/REPLACE_WITH_HA_PASSWORD/$HA_PASSWORD/g" \
        -e "s/REPLACE_WITH_UPSMON_USER/$USER/g" \
        -e "s/REPLACE_WITH_UPSMON_GROUP/$GROUP/g" \
        -e "s/REPLACE_WITH_UPSMON_PASSWORD/$UPSMON_PASSWORD/g" \
        -e "s|REPLACE_WITH_BREW_PREFIX|$BREW_PREFIX|g" \
        | sudo tee "$to" > /dev/null

    echo "$from -> $to"
}

log_substep 'Installing configuration files...'

mkdir -pv "$CONFIG_DIR"

if [[ ! -f "$BREW_PREFIX/etc/nut/upsd.users" ]]; then
    install_config upsd.users "$CONFIG_DIR/upsd.users"
else
    install_config "$CONFIG_DIR/upsd.users" "$CONFIG_DIR/upsd.users"
fi

UPSMON_PASSWORD=$(
    awk '
      /^\[upsmon\]/ { flag=1; next }
      /^\[/         { flag=0 }
      flag && /^[[:space:]]*password[[:space:]]*=/ { print $3 }
    ' "$CONFIG_DIR/upsd.users"
)

install_config upsmon.conf "$CONFIG_DIR/upsmon.conf"
install_config nut.conf "$CONFIG_DIR/nut.conf"
install_config ups.conf "$CONFIG_DIR/ups.conf"
install_config upsd.conf "$CONFIG_DIR/upsd.conf"

sudo chown -v "root:$GROUP" "$CONFIG_DIR"/*.{conf,users}
sudo chmod -v 640 "$CONFIG_DIR"/*.{conf,users}

log_substep 'Installing NUT driver daemon...'
install_config local.nut-driver.plist /Library/LaunchDaemons/local.nut-driver.plist
sudo chown -v root:wheel /Library/LaunchDaemons/local.nut-driver.plist
sudo chmod -v 644 /Library/LaunchDaemons/local.nut-driver.plist
plutil -lint /Library/LaunchDaemons/local.nut-driver.plist

log_substep 'Installing NUT server daemon...'
install_config local.nut-server.plist /Library/LaunchDaemons/local.nut-server.plist
sudo chown -v root:wheel /Library/LaunchDaemons/local.nut-server.plist
sudo chmod -v 644 /Library/LaunchDaemons/local.nut-server.plist
plutil -lint /Library/LaunchDaemons/local.nut-server.plist

log_substep 'Installing NUT monitor daemon...'
install_config local.nut-monitor.plist /Library/LaunchDaemons/local.nut-monitor.plist
sudo chown -v root:wheel /Library/LaunchDaemons/local.nut-monitor.plist
sudo chmod -v 644 /Library/LaunchDaemons/local.nut-monitor.plist
plutil -lint /Library/LaunchDaemons/local.nut-monitor.plist

log_substep 'Initializing runtime directories...'
mkdir -pv "$LOG_DIR"
touch "$LOG_DIR"/nut-{driver,server,monitor}.log
mkdir -pv "$RUN_DIR"
sudo chown -v "root:$GROUP" "$RUN_DIR"
sudo chmod -v 775 "$RUN_DIR"
mkdir -pv "$STATE_DIR"
chmod -v 700 "$STATE_DIR"

log_substep 'Initializing NUT daemons...'
if launchctl print system/local.nut-monitor >/dev/null 2>&1 ; then
    sudo launchctl bootout system /Library/LaunchDaemons/local.nut-monitor.plist
fi

wait_while 'Waiting for upsmon to exit' 100 0.1 \
  pgrep -x upsmon

if launchctl print system/local.nut-server >/dev/null 2>&1 ; then
    sudo launchctl bootout system /Library/LaunchDaemons/local.nut-server.plist
fi

if launchctl print system/local.nut-driver >/dev/null 2>&1 ; then
    sudo launchctl bootout system /Library/LaunchDaemons/local.nut-driver.plist
fi

sudo launchctl bootstrap system /Library/LaunchDaemons/local.nut-driver.plist

wait_while 'Waiting for UPS driver socket' 100 0.1 \
  test ! -S "$STATE_DIR/usbhid-ups-basement_ups"

sudo launchctl bootstrap system /Library/LaunchDaemons/local.nut-server.plist

ups_not_ready() {
  local ups_status

  ! ups_status="$(upsc "$1" ups.status 2>/dev/null)" ||
    [[ "$ups_status" == *WAIT* ]] ||
    [[ "$ups_status" != *OL* && "$ups_status" != *OB* ]]
}

wait_while 'Waiting for UPS to become ready' 100 0.1 \
  ups_not_ready basement_ups@localhost

sudo launchctl bootstrap system /Library/LaunchDaemons/local.nut-monitor.plist
