# File: /etc/nixos/flake.nix
#
# Description:
{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-24.11";
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";
    impermanence.url = "github:nix-community/impermanence";
    impermanence.inputs.nixpkgs.follows = "nixpkgs";
  };
  outputs =
    {
      self,
      nixpkgs,
      disko,
      impermanence,
      ...
    }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      nixosConfigurations."nixos-server" = nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          ./configuration.nix
          disko.nixosModules.disko
          impermanence.nixosModules.impermanence
        ];
      };

      # Interactive installer, run from the NixOS installer ISO: see scripts/install.sh.
      # The tools that must match the running kernel (zfs, lvm) or the installer (nix, nixos-install) are not listed
      # here: they come from the NixOS installer.
      packages.${system}.installer = pkgs.writeShellApplication {
        name = "nixos-server-install";
        runtimeInputs = [
          disko.packages.${system}.disko
          pkgs.git
          pkgs.jq
          pkgs.mkpasswd
        ];
        # Commit of this repository the installer was started from, so that it installs the same configuration.
        # Empty if unknown (e.g. when started from a local copy with uncommitted changes).
        runtimeEnv.INSTALLER_REV = self.rev or "";
        text = builtins.readFile ../scripts/install.sh;
      };
      apps.${system}.install = {
        type = "app";
        program = "${self.packages.${system}.installer}/bin/nixos-server-install";
        meta.description = "Install NixOS with this configuration (erases the disks declared in disko.nix)";
      };
    };
}
