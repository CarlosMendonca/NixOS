{
  osConfig,
  lib,
  pkgs,
  pkgs-unstable,
  pkgs-llm-agents,
  ...
}:
{
  config = lib.mkIf osConfig.roles.development.enable {
    services.shpool.enable = true;

    programs.zed-editor = {
      enable = true;
      package = pkgs-unstable.zed-editor;
      installRemoteServer = true;
    };

    home.packages = [
      pkgs-unstable.devenv
      pkgs.github-desktop
      pkgs.gh
      pkgs.lazygit
      # pkgs.starship # TODO enable with "programs.starship.enable = true" instead

      pkgs-llm-agents.antigravity-cli
      pkgs-llm-agents.claude-code
      pkgs-llm-agents.opencode

      pkgs-unstable.antigravity-ide
      # pkgs-unstable.code-cursor
    ];
  };
}
