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
  };

  home.packages = [ ];
}
