{
  description = "CarlosMendonca's NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    llm-agents.url = "github:numtide/llm-agents.nix";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      nixpkgs-unstable,
      home-manager,
      llm-agents,
      sops-nix,
      disko,
      ...
    }:
    let
      mkHost =
        hostPath:
        let
          host = import hostPath;
          pkgs-unstable = import nixpkgs-unstable {
            inherit (host) system;
            config.allowUnfree = host.allowUnfree;
          };
          pkgs-llm-agents = llm-agents.packages.${host.system};
        in
        nixpkgs.lib.nixosSystem {
          inherit (host) system;
          specialArgs = {
            inherit pkgs-unstable pkgs-llm-agents;
          };
          modules = [
            host.module
            (_: {
              nixpkgs.config.allowUnfree = host.allowUnfree; # extracting the allowUnfree setting to the flake level
              home-manager = {
                extraSpecialArgs = {
                  inherit pkgs-unstable pkgs-llm-agents;
                };
                sharedModules = [
                  sops-nix.homeManagerModules.sops
                ];
                useGlobalPkgs = true;
                useUserPackages = true;
              };
            })
            home-manager.nixosModules.home-manager
            sops-nix.nixosModules.sops
            disko.nixosModules.disko
          ];
        };
    in
    {
      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt-tree;

      nixosConfigurations = {
        X13-NixOS = mkHost ./hosts/X13-NixOS;
        X299-NixOS = mkHost ./hosts/X299-NixOS;
      };
    };
}
