conf=/etc/avahi/avahi-daemon.conf

if grep -qx 'publish-aaaa-on-ipv4=no' "$conf"; then
    log_info 'AAAA over IPv4 already disabled.'
    delta "$conf.bak" "$conf" || [[ $? -eq 1 ]]
else
    log_substep 'Disabling AAAA over IPv4...'

    sudo sed -i.bak -E \
        's/^#?publish-aaaa-on-ipv4=.*/publish-aaaa-on-ipv4=no/' \
        "$conf"

    delta "$conf.bak" "$conf" || [[ $? -eq 1 ]]

    log_substep 'Restarting Avahi daemon...'
    systemd_restart system avahi-daemon.service
fi
