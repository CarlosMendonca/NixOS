{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.roles.remoting = {
    enable = lib.mkEnableOption "Remote access role configuration";
  };

  config = lib.mkIf config.roles.remoting.enable (
    lib.mkMerge [
      {
        services.openssh = {
          enable = true;
          settings = {
            PasswordAuthentication = false;
            KbdInteractiveAuthentication = false;
            PermitRootLogin = "no";
          };
          openFirewall = true;
        };
      }

      (lib.mkIf config.services.desktopManager.gnome.enable {
        # grdctl --system invokes /run/wrappers/bin/pkexec (opt-in since NixOS 26.11)
        security.polkit.enablePkexecWrapper = true;

        services.gnome.gnome-remote-desktop.enable = true;

        networking.firewall = {
          allowedTCPPorts = [ 3389 ];
          allowedUDPPorts = [ 3389 ];
        };

        sops.secrets = {
          "remoting/rdp/username" = {
            restartUnits = [
              "gnome-remote-desktop-setup.service"
              "gnome-remote-desktop.service"
            ];
          };
          "remoting/rdp/password" = {
            restartUnits = [
              "gnome-remote-desktop-setup.service"
              "gnome-remote-desktop.service"
            ];
          };
        };

        systemd.services = {
          gnome-remote-desktop.wantedBy = [ "graphical.target" ];

          gnome-remote-desktop-setup = {
            description = "Configure GNOME Remote Desktop (Remote Login over RDP)";
            after = [
              "dbus.service"
              "polkit.service"
              "systemd-tmpfiles-setup.service"
            ];
            before = [ "gnome-remote-desktop.service" ];
            wantedBy = [ "graphical.target" ];

            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
            };

            path = [
              pkgs.coreutils
              pkgs.gnome-remote-desktop
              pkgs.openssl
            ];

            script = ''
              set -euo pipefail
              # grdctl --system invokes NixOS's setuid pkexec wrapper to run as gnome-remote-desktop
              export PATH="/run/wrappers/bin:$PATH"

              CERT_DIR="/var/lib/gnome-remote-desktop"
              CERT="$CERT_DIR/rdp-tls.crt"
              KEY="$CERT_DIR/rdp-tls.key"
              USER_FILE="${config.sops.secrets."remoting/rdp/username".path}"
              PASS_FILE="${config.sops.secrets."remoting/rdp/password".path}"

              if [ ! -r "$USER_FILE" ] || [ ! -r "$PASS_FILE" ]; then
                echo "RDP credential secret files not available yet; skipping setup." >&2
                exit 0
              fi

              install -d -m 0700 -o gnome-remote-desktop -g gnome-remote-desktop "$CERT_DIR"

              if [ ! -f "$CERT" ] || [ ! -f "$KEY" ]; then
                openssl req -x509 -newkey rsa:4096 -sha256 -days 3650 -nodes \
                  -keyout "$KEY" -out "$CERT" \
                  -subj "/CN=${config.networking.hostName}"
                chown gnome-remote-desktop:gnome-remote-desktop "$CERT" "$KEY"
                chmod 0644 "$CERT"
                chmod 0600 "$KEY"
              fi

              USERNAME="$(tr -d '\r\n' < "$USER_FILE")"
              PASSWORD="$(tr -d '\r\n' < "$PASS_FILE")"

              grdctl --system rdp set-tls-cert "$CERT"
              grdctl --system rdp set-tls-key "$KEY"
              grdctl --system rdp set-credentials "$USERNAME" "$PASSWORD"
              grdctl --system rdp enable
            '';
          };
        };
      })
    ]
  );
}
