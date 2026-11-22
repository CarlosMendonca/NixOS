{ pkgs, ... }:

{
  # https://devenv.sh/packages/
  packages = [
    pkgs.git
    pkgs.nixfmt
    pkgs.statix
    pkgs.deadnix
  ];

  # https://devenv.sh/languages/
  languages.nix.enable = true;

  # https://devenv.sh/scripts/
  scripts = {
    lint.exec = ''
      statix check .
      deadnix --fail .
    '';
    fmt.exec = ''
      nix fmt
    '';
    fmt-check.exec = ''
      nixfmt --check .
    '';
  };

  # https://devenv.sh/tests/
  enterTest = ''
    statix check .
    deadnix --fail .
  '';

  # https://devenv.sh/git-hooks/
  git-hooks.hooks = {
    nixfmt.enable = true;
    statix.enable = true;
    deadnix.enable = true;
  };
}
