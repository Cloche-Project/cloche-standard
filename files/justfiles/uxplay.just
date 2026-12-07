# Enable UxPlay (AirPlay mirroring receiver) as a user service.
# Upstream explicitly recommends against running it as a root/system
# service, so this wires it up under the logged-in user's session instead.
[group('cloche')]
enable-uxplay:
    #!/usr/bin/env bash
    set -euo pipefail
    mkdir -p ~/.config/systemd/user
    # Drop an older unit's default.target link before rewriting it (see the unit's comment).
    systemctl --user disable uxplay.service 2>/dev/null || true
    cat > ~/.config/systemd/user/uxplay.service <<'EOF'
    [Unit]
    Description=AirPlay Unix mirroring server
    # Start only inside the graphical session. Started earlier (default.target), uxplay has no
    # Wayland display yet, GStreamer falls back to kmssink and uxplay takes the GPU, so the
    # session's compositor fails with EBUSY on /dev/dri/card* and the login hangs.
    PartOf=graphical-session.target
    After=graphical-session.target

    [Service]
    Type=simple
    ExecStart=uxplay -p
    Restart=on-failure

    [Install]
    WantedBy=graphical-session.target
    EOF
    systemctl --user daemon-reload
    systemctl --user enable uxplay.service
    # Start it now only if a desktop session is running (not from a TTY login).
    if systemctl --user is-active -q graphical-session.target; then
        systemctl --user start uxplay.service
    fi
    echo "Opening AirPlay ports on the local network (sudo required)..."
    sudo firewall-cmd --zone=public --add-port=7000-7001/tcp --add-port=7100/tcp --add-port=6000-6001/udp --add-port=7011/udp --permanent
    sudo firewall-cmd --reload
    echo "UxPlay enabled. Your device should now show up as an AirPlay receiver on the local network."
    echo "Check status with: systemctl --user status uxplay.service"

# Disable and remove the UxPlay user service
[group('cloche')]
disable-uxplay:
    systemctl --user disable --now uxplay.service 2>/dev/null || true
    rm -f ~/.config/systemd/user/uxplay.service
    systemctl --user daemon-reload
    echo "Closing AirPlay ports (sudo required)..."
    sudo firewall-cmd --zone=public --remove-port=7000-7001/tcp --remove-port=7100/tcp --remove-port=6000-6001/udp --remove-port=7011/udp --permanent 2>/dev/null || true
    sudo firewall-cmd --reload
    echo "UxPlay service disabled and removed."
