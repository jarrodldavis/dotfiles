log_substep "Setting up nftables as default backend..."
for family in iptables ip6tables; do
    for suffix in '' -save -restore; do
        symlink \
            "$(brew --prefix iptables)/sbin/${family}-nft${suffix}" \
            "$(brew --prefix)/bin/${family}${suffix}"
    done
done
