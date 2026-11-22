# NixOS Configuration Repo

My NixOS configuration repo. Important notes: I don't know what I'm doing, I'm learning from others, and if you want to learn from this repo, make sure this is one of many data points in your learning journey.

## Layout

Repo is organized around the hosts that get configured:

* `X299-NixOS`: Intel desktop with NVIDIA GPU
* `X13-NixOS`: AMD laptop with NVIDIA dGPU (and `no-dGPU` specialisation)

## Flake Checks & Formatting

Check flake outputs or format Nix files:

```bash
$ nix flake show
$ nix flake check
$ nix fmt
```

With `devenv` (`devenv shell`), `statix`, `deadnix`, and `nixfmt` are available (plus `lint`, `fmt`, and `fmt-check` helper scripts and git hooks).

## Getting Started (bare metal)

From the minimal ISO image, configure Wi-Fi (if needed):
```bash
$ sudo -i
$ systemctl start wpa_supplicant
$ wpa_cli
```

From `wpa_cli` do:
```
> add_network
> set_network 0 ssid "SSID"
> set_network 0 psk "password"
> enable_network 0
> quit
```

Partition the disk and leave the Windows boot partition (`SYSTEM`) alone. A [partition script](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/oem-deployment-of-windows-desktop-editions-sample-scripts?view=windows-11&preserve-view=true#createpartitions-uefitxt) for Windows is available on Microsoft documentation.

Mount partitions, then install with (replace `X13-NixOS` with `X299-NixOS` as appropriate):
```bash
$ nixos-install --flake .#X13-NixOS
```

Set the password for user `carlos` with:
```bash
$ nixos-enter --root /mnt -c "passwd carlos"
$ reboot now
```

## Day-to-Day & Maintenance

Rebuild and switch using `nh` (enabled system-wide) or `nixos-rebuild`:
```bash
$ nh os switch .
```

If the `/boot` partition becomes full, you can inspect and clean old generations:
```bash
$ df -h /boot
$ ls -lh /boot/EFI/nixos
$ nixos-rebuild list-generations
```

Clean old generations and collect garbage (automatic weekly cleanup is enabled via `programs.nh.clean`):
```bash
$ nh clean all --keep-since 15d --keep 5
```

Or with standard Nix commands:
```bash
$ sudo nix-collect-garbage --delete-older-than 15d
$ sudo nix-env --profile /nix/var/nix/profiles/system --delete-generations +5
$ sudo nix-collect-garbage -d
```

Force rebuild for remaining generations (to clean up boot entries):
```bash
$ sudo /run/current-system/bin/switch-to-configuration boot
```

## TO-DOs

* Expand to Darwin
* Secrets
* Disk encryption
* Hibernation
* Overlays, to modify packages if necessary
* Terminal and vscode themes

### DONE
* `nh` for rebuilds and periodic garbage collection
* `statix`, `deadnix`, and `nixfmt` via `devenv` and `nix fmt`
* Gnome keybindings for `show-screenshot-ui=['<Shift><Super>s']`, see https://discourse.nixos.org/t/nixos-options-to-configure-gnome-keyboard-shortcuts/7275
* Gnome fractional scaling, see https://discourse.nixos.org/t/how-to-set-fractional-scaling-via-nix-configuration-for-gnome-wayland/56774
* GDM and Gnome wallpapers
* Flakes
* home-manager