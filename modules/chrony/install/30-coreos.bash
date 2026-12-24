log_substep 'Configuring clock synchronization for calendar timers...'
check_sudo

# Avoid delaying multi-user.target when NTP is unavailable.
run_systemctl system add-wants timers.target chrony-wait.service
