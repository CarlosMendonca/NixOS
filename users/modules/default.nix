{ config, ... }:
{
  imports = [
    ./desktop.nix
    ./development.nix
  ];

  sops = {
    defaultSopsFile = ../../secrets/secrets.yaml;
    defaultSopsFormat = "yaml";
    age.keyFile = "${config.home.homeDirectory}/.config/sops/age/keys.txt";
  };

  programs = {
    bash = {
      enable = true;
      historySize = -1;
      historyFileSize = -1;
      historyControl = [
        "ignoredups"
        "ignorespace"
      ];
      historyIgnore = [
        "ls"
        "exit"
      ];
    };

    git = {
      enable = true;
      settings.init.defaultBranch = "main";
    };

    ssh = {
      enable = true;
      enableDefaultConfig = false;
      settings = {
        "x299 X299-NixOS" = {
          HostName = "X299-NixOS";
          User = config.home.username;
          IdentityFile = "~/.ssh/nixos_id_ed25519";
          IdentitiesOnly = true;
        };
        "x13 X13-NixOS" = {
          HostName = "X13-NixOS";
          User = config.home.username;
          IdentityFile = "~/.ssh/nixos_id_ed25519";
          IdentitiesOnly = true;
        };
      };
    };
  };

  home.packages = [ ];
}
