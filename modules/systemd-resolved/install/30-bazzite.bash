# Allow Flatpak applications to resolve .local names while Avahi advertises them.
# https://github.com/ublue-os/bazzite/issues/5584
check_sudo

conf=/etc/systemd/resolved.conf.d/60-mdns.conf

if ! cmp -s "$module_dir/60-mdns.conf" "$conf"; then
    log_substep 'Enabling resolver-only mDNS in systemd-resolved...'
    install_config 60-mdns.conf "$conf"
else
    log_info 'Resolver-only mDNS configuration already installed.'
fi

# Apply the configuration even if a previous restart failed.
log_substep 'Restarting systemd-resolved...'
systemd_restart system systemd-resolved.service

log_substep 'Configuring mDNS on active Ethernet and Wi-Fi connections...'
connections=$(nmcli --terse --escape no --fields UUID,TYPE,DEVICE connection show --active)

found=false
while IFS=: read -r uuid type device; do
    case "$type" in
        ethernet|802-3-ethernet|wifi|802-11-wireless) ;;
        *) continue ;;
    esac
    [[ -n "$uuid" && -n "$device" && "$device" != '--' ]] || continue

    found=true
    mdns=$(nmcli --get-values connection.mdns connection show uuid "$uuid")
    case "$mdns" in
        1|resolve|'1 (resolve)') ;;
        *) sudo nmcli connection modify uuid "$uuid" connection.mdns resolve ;;
    esac

    # Reapply even on subsequent runs so an earlier failed reapply can be retried.
    if ! sudo nmcli device reapply "$device"; then
        log_warning "Could not reapply $device; reactivate connection $uuid manually."
    fi
done <<< "$connections"

if ! "$found"; then
    log_warning 'No active Ethernet or Wi-Fi connection; rerun when connected.'
fi

resolvectl status
