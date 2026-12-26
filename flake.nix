{
  description = "Hyprland on Nixos";

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    velvet = {
      url = "github:ratneshpkn/velvet";
    };
  };

  outputs = { self, nixpkgs, home-manager, velvet, ... }:
    let
      lib = nixpkgs.lib;

      devices = builtins.attrNames (
        lib.filterAttrs (_: t: t == "directory") (builtins.readDir ./devices)
      );

      flakeRoot =
        if builtins.pathExists /etc/nixos/flake-root
        then builtins.readFile /etc/nixos/flake-root
        else throw "/etc/nixos/flake-root missing — run install.sh first";

      mkHost = device: lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit flakeRoot; };
        modules = [
          ./configuration.nix
          ./devices/${device}/${device}.nix
          ./app-config.nix
          velvet.nixosModules.default
          home-manager.nixosModules.home-manager
          {
            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              sharedModules = [ velvet.homeManagerModules.default ];
              users.r = import ./home.nix;
              extraSpecialArgs = { inherit flakeRoot; };
              backupFileExtension = "backup";
            };
          }
        ];
      };
    in {
      nixosConfigurations = lib.genAttrs devices mkHost;
    };
}
