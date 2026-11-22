# TODO

Main structure:
- flake.nix
- hosts/
  - X13-NixOS/
  - X299-NixOS/
- modules/                  # system roles
  - default.nix             # common
  - bluetooth.nix
  - containers.nix
  - desktop.nix
  - development.nix
  - external-monitor.nix
  - laptop.nix
  - nvidia/
  - remoting.nix
  - retro-gaming.nix
  - sound.nix
  - virtualization.nix
- overlays/                 # (planned) modifications to nixpkgs packages
- pkgs/                     # (planned) custom packages
- users/
  - carlos.nix
  - modules/