{
  description = "Server flake";
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  outputs =
    inputs@{
      nixpkgs,
      flake-parts,
      sops-nix,
      ...
    }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      perSystem =
        { pkgs, system, ... }:
        {
          formatter = pkgs.nixfmt-tree;
          devShells.default = pkgs.mkShell {
            packages = with pkgs; [
              age
              fzf
              k9s
              micro
              sops
              wireguard-tools
              smartmontools
              yamllint
            ];
          };
        };
      flake = {
        nixosConfigurations = {
          ovh-1 = nixpkgs.lib.nixosSystem {
            system = "x86_64-linux";
            specialArgs = { inherit inputs; };
            modules = [
              ./config.nix
              ./secrets.nix
              ./base.nix
              ./wireguard-mesh.nix
              ./ovh-1/index.nix
              sops-nix.nixosModules.sops
            ];
          };
          home-2 = nixpkgs.lib.nixosSystem {
            system = "x86_64-linux";
            specialArgs = { inherit inputs; };
            modules = [
              ./config.nix
              ./secrets.nix
              ./base.nix
              ./wireguard-mesh.nix
              ./home-2/index.nix
              sops-nix.nixosModules.sops
            ];
          };
          hetzner-1 = nixpkgs.lib.nixosSystem {
            system = "x86_64-linux";
            specialArgs = { inherit inputs; };
            modules = [
              ./config.nix
              ./secrets.nix
              ./base.nix
              ./wireguard-mesh.nix
              ./hetzner-1/index.nix
              sops-nix.nixosModules.sops
            ];
          };
          racknerd-1 = nixpkgs.lib.nixosSystem {
            system = "x86_64-linux";
            specialArgs = { inherit inputs; };
            modules = [
              ./config.nix
              ./secrets.nix
              ./base.nix
              ./wireguard-mesh.nix
              ./racknerd-1/index.nix
              sops-nix.nixosModules.sops
            ];
          };
        };
      };
    };
}
