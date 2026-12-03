# NixOS Configuration Repo

My NixOS configuration repo. Important notes: I don't know what I'm doing, I'm learning from others, and if you want to learn from this repo, make sure this is one of many data points in your learning journey.

## Layout

Repo is organized around the hosts that get configured:

* `X299-NixOS`: Intel desktop with NVIDIA GPU
* `X13-NixOS`: AMD laptop with NVIDIA dGPU (defaulting to `supergfxd` Integrated mode)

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

### 1. Partition & Format Declaratively (`disko`, full-wipe Order A)

Disk layouts are declared via [`disko`](https://github.com/nix-community/disko) in [modules/disko-dualboot.nix](modules/disko-dualboot.nix) and parameterized per host under `hardware.dualbootDisk`. Both hosts share the same GPT partition structure with a **1 GiB shared ESP (`/boot`)**, **Btrfs** (`compress=zstd:1`, `noatime`) with `@`, `@home`, `@nix`, `@log`, and `@snapshots` subvolumes, and a dedicated hibernation swap partition (`RAM + √RAM`):

| Host | Target Drive (`by-id`) | ESP | MSR | Windows (`C:`) | Recovery | Swap (Hibernate) | NixOS (Btrfs) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `X13-NixOS` | `WD_BLACK_SN770M_2TB` | 1 GiB | 16 MiB | 911 GiB | 1 GiB | 38 GiB | ~912 GiB (`100%`) |
| `X299-NixOS` | `Samsung_SSD_970_PRO_1TB` (`...255F`) | 1 GiB | 16 MiB | 440 GiB | 1 GiB | 72 GiB | ~440 GiB (`100%`) |

*(On `X299-NixOS`, the secondary 1 TB NTFS data drive `...260N` is omitted from `disko` so it is never touched.)*

> **Warning:** `--mode destroy,format` **wipes the entire target drive**, including any existing Windows install. Back up personal data, BitLocker recovery keys, `/etc/ssh/ssh_host_ed25519_key*`, and `~/.config/sops/age/keys.txt` to a secure location first.

1. Clone this repo (or point `--flake` directly at GitHub) and run `disko` to wipe, partition, and format the drive (replace `X13-NixOS` with `X299-NixOS` as appropriate):
   ```bash
   $ nix --experimental-features "nix-command flakes" run github:nix-community/disko/latest -- \
       --mode destroy,format --flake .#X13-NixOS
   ```
2. **Install Windows first:** reboot into the Windows installer USB, select the pre-created `Windows` partition (`p3`) — **do not delete `p1` (ESP), `p2` (MSR), `p5` (swap), or `p6` (nixos)** — and let Windows install into `p3` (it will reuse the 1 GiB ESP and write `EFI/Microsoft` there).
3. **Mount for NixOS install:** reboot back into the NixOS minimal ISO, connect Wi-Fi if needed, and mount the existing partitions without reformatting:
   ```bash
   $ nix --experimental-features "nix-command flakes" run github:nix-community/disko/latest -- \
       --mode mount --flake .#X13-NixOS
   $ findmnt /mnt /mnt/boot /mnt/home /mnt/nix /mnt/var/log /mnt/.snapshots
   ```

### 2. Install NixOS (`sops-nix` host-key flows)

With `/mnt` mounted, choose one of the two `sops-nix` host-key flows:

#### Option A: Standard install / reinstall (new SSH host key + rekey)
1. Install NixOS (replace `X13-NixOS` with `X299-NixOS` as appropriate):
   ```bash
   $ nixos-install --flake .#X13-NixOS
   ```
   *(During install, `sops-nix` will warn that it cannot decrypt `secrets/secrets.yaml` yet because `/etc/ssh/ssh_host_ed25519_key` is generated on first boot — that is expected.)*
2. Set a login password for `carlos` before rebooting (SSH key login also works immediately):
   ```bash
   $ nixos-enter --root /mnt -c "passwd carlos"
   $ reboot now
   ```
3. After first boot, convert the newly generated SSH host key to an `age` public key:
   ```bash
   $ nix run nixpkgs#ssh-to-age < /etc/ssh/ssh_host_ed25519_key.pub
   ```
4. Restore your admin key from a secure location to `~/.config/sops/age/keys.txt` (`chmod 600`), or run step 5 from another machine that already has it.
5. Replace (or add) the host's `&host_<name>` entry in [.sops.yaml](.sops.yaml), re-encrypt secrets, apply, and commit:
   ```bash
   $ sops updatekeys secrets/secrets.yaml
   $ nh os switch .
   ```

#### Option B: Zero-rekey reinstall (restore backed-up SSH host key)
If you backed up the host's `/etc/ssh/ssh_host_ed25519_key` (and `.pub`) in a secure location:
1. Restore the key before running `nixos-install`:
   ```bash
   $ mkdir -p /mnt/etc/ssh
   # copy ssh_host_ed25519_key and ssh_host_ed25519_key.pub into /mnt/etc/ssh/
   $ chmod 600 /mnt/etc/ssh/ssh_host_ed25519_key
   $ chmod 644 /mnt/etc/ssh/ssh_host_ed25519_key.pub
   ```
2. Install and reboot:
   ```bash
   $ nixos-install --flake .#X13-NixOS
   $ reboot now
   ```
   `sops-nix` decrypts `secrets/secrets.yaml` automatically during install (setting `carlos`'s initial password without `passwd` or rekeying).
3. After boot, restore `~/.config/sops/age/keys.txt` (`chmod 600`) from a secure location if you want to edit secrets or use Home Manager secrets on this host.

## Day-to-Day & Maintenance

Rebuild, test, and update packages using `nh` (enabled system-wide) or standard Nix commands from the repo root:

| Task | `nh` | Standard Nix |
| --- | --- | --- |
| Build & switch (set as boot default) | `nh os switch -a .` | `sudo nixos-rebuild switch --flake .` |
| Update all flake inputs & switch | `nh os switch -u -a .` | `nix flake update && sudo nixos-rebuild switch --flake .` |
| Update a single input (e.g. `llm-agents`, `nixpkgs-unstable`) & switch | `nh os switch -U <input> -a .` | `nix flake update <input> && sudo nixos-rebuild switch --flake .` |
| Test temporarily (no boot entry; reboot reverts) | `nh os test .` | `sudo nixos-rebuild test --flake .` |
| Apply on next boot (no live restarts; good for kernel/NVIDIA/GNOME updates) | `nh os boot .` | `sudo nixos-rebuild boot --flake .` |
| Build only (preview changes without activating) | `nh os build .` | `nixos-rebuild build --flake .` |

`nh` flags (`-u` update all inputs, `-U <input>` update one input, `-a` show package diff and ask before activating) work with `switch`, `test`, `boot`, and `build`.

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

## Adding a New Host

1. **Create the host directory** under `hosts/<hostname>/` (e.g. copy an existing host under `hosts/`):
   * `default.nix` — flake-level host parameters (`system`, `module = ./configuration.nix`, `allowUnfree`).
   * `configuration.nix` — hostname (`networking.hostName`), enabled `roles.*`, enabled `users.*`, and host-specific overrides.
   * `hardware-configuration.nix` — generated via `nixos-generate-config --no-filesystems` on the target machine, plus `hardware.dualbootDisk` (`disko`), kernel, GPU/NVIDIA, and display settings.
2. **Register the host in [flake.nix](flake.nix)** inside `nixosConfigurations`:
   ```nix
   <hostname> = mkHost ./hosts/<hostname>;
   ```
3. **Install NixOS** (see [Getting Started](#getting-started-bare-metal) above), then boot into the new host.
   * On the very first boot before its host key is registered in `.sops.yaml`, `sops-nix` cannot decrypt secrets yet (you can set a temporary login password via `nixos-enter --root /mnt -c "passwd carlos"` during install).
4. **Authorize the host for `sops-nix` secrets:**
   * On the new host, convert its SSH host key to an `age` public key:
     ```bash
     nix run nixpkgs#ssh-to-age < /etc/ssh/ssh_host_ed25519_key.pub
     ```
   * On a machine with your admin key (`~/.config/sops/age/keys.txt`), add the new `&host_<name>` key to [.sops.yaml](.sops.yaml) (under `keys` and any matching `creation_rules`), then re-encrypt secret files:
     ```bash
     sops updatekeys secrets/secrets.yaml
     ```
   * Commit, push, pull on the new host, and run `nh os switch .`.
5. **(Optional) Restore your admin `age` key** from a secure location to `~/.config/sops/age/keys.txt` (`chmod 600`) if you want to edit secrets or use Home Manager secrets on this host.

## Secrets (`sops-nix`)

Secrets are encrypted in git under `secrets/` using [`sops-nix`](https://github.com/Mic92/sops-nix) and `age` keys defined in [.sops.yaml](.sops.yaml).

* **Admin key:** `~/.config/sops/age/keys.txt` (keep a backup in a secure location and restore it on any machine where you edit secrets or use Home Manager secrets).
* **Host decryption:** Each NixOS host automatically decrypts system secrets using its `/etc/ssh/ssh_host_ed25519_key`.
* **Edit secrets** (inside `devenv shell`):
  ```bash
  sops secrets/secrets.yaml
  ```
* **Update `carlos` initial password hash:**
  ```bash
  nix run nixpkgs#mkpasswd -- -m yescrypt
  ```
  Paste the resulting hash into `users.carlos.initial_password_hash` via `sops secrets/secrets.yaml`. *(Because `users.mutableUsers` is `true` by default, this only applies when creating `carlos` on a fresh install and will not overwrite an existing password.)*
* **Update GNOME Remote Login (RDP) credentials:**
  Edit `remoting.rdp.username` and `remoting.rdp.password` via `sops secrets/secrets.yaml`, then run `nh os switch .`.

## TO-DOs

* Investigate NVIDIA Runtime D3 (`D3cold`) on `X13-NixOS` in `Hybrid` mode (`/proc/driver/nvidia/gpus/0000:01:00.0/power` currently reports `Runtime D3 status: Not supported` on kernel `7.3.5` + `nvidia-open 620.73.04`; try `nvidia-drm.fbdev=0`, `NVreg_DynamicPowerManagement=0x03`, or testing an LTS kernel + stable NVIDIA — workaround on battery is `supergfxctl -m Integrated`)
* Expand to Darwin
* Disk encryption
* Hibernation
* Overlays, to modify packages if necessary
* Terminal and vscode themes

### DONE
* Declarative Btrfs partitioning & dual-boot layout via `disko`
* `sops-nix` secrets management
* `nh` for rebuilds and periodic garbage collection
* `statix`, `deadnix`, and `nixfmt` via `devenv` and `nix fmt`
* Gnome keybindings for `show-screenshot-ui=['<Shift><Super>s']`, see https://discourse.nixos.org/t/nixos-options-to-configure-gnome-keyboard-shortcuts/7275
* Gnome fractional scaling, see https://discourse.nixos.org/t/how-to-set-fractional-scaling-via-nix-configuration-for-gnome-wayland/56774
* GDM and Gnome wallpapers
* Flakes
* home-manager