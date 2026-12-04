{
  description = "nix configuration by thibautvas";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    templates = {
      url = "github:thibautvas/flake-templates/linux";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    gitutils-nvim = {
      url = "github:thibautvas/gitutils.nvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    ebro = {
      url = "github:thibautvas/ebro";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nix-darwin,
      home-manager,
      templates,
      gitutils-nvim,
      ebro,
    }:
    let
      inherit (nixpkgs) lib;

      vimOverlay = final: prev: {
        vimPlugins = prev.vimPlugins // {
          gitutils-nvim = gitutils-nvim.packages.${prev.stdenv.hostPlatform.system}.default;
        };
      };

      perSystem = lib.genAttrs [ "x86_64-linux" "aarch64-darwin" ] (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          vimPkgs = pkgs.extend vimOverlay;

          mkPkgSet = builtins.mapAttrs (
            _: value:
            (value.pkgs or pkgs).callPackage value.module (
              {
                inherit self;
              }
              // (value.extraAttrs or { })
            )
          );

        in
        {
          inherit pkgs;

          flkPkgs = mkPkgSet {
            bash.module = ./modules/bash.nix;
            nvim-git = {
              module = ./modules/nvim.nix;
              pkgs = vimPkgs;
              extraAttrs.wrapGit = true;
            };
          };

          appPkgs = mkPkgSet (
            {
              nvim = {
                module = ./modules/nvim.nix;
                pkgs = vimPkgs;
              };
              firefox.module = ./modules/firefox.nix;
            }
            // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
              foot.module = ./modules/foot.nix;
              river = {
                module = ./modules/river.nix;
                extraAttrs = {
                  inherit (ebro.packages.${system}) river;
                  ebro = ebro.packages.${system}.ebro.override {
                    configFile = ./dotfiles/ebro.zig;
                  };
                };
              };
            }
          );

          bldPkgs = mkPkgSet {
            localbin.module = ./modules/localbin.nix;
          };
        }
      );

    in
    {
      # system config: nixos host and guest
      nixosConfigurations = lib.genAttrs [ "host" "guest" ] (
        machine:
        lib.nixosSystem {
          pkgs = nixpkgs.legacyPackages.x86_64-linux;
          modules = [ ./machines/nixos/configuration.nix ];
          specialArgs = {
            inherit self templates machine;
          };
        }
      );

      # system config: darwin
      darwinConfigurations.darwin = nix-darwin.lib.darwinSystem {
        pkgs = nixpkgs.legacyPackages.aarch64-darwin;
        modules = [ ./machines/darwin/configuration.nix ];
        specialArgs = {
          inherit self templates;
          machine = "darwin";
        };
      };

      # home-manager config: linux host and guest, darwin
      homeConfigurations = lib.genAttrs [ "host" "guest" "darwin" ] (
        machine:
        let
          system = if machine == "darwin" then "aarch64-darwin" else "x86_64-linux";
        in
        home-manager.lib.homeManagerConfiguration {
          pkgs = nixpkgs.legacyPackages.${system};
          modules = [
            ./machines/common/base.nix
            ./machines/common/settings.nix
            {
              home = rec {
                stateVersion = "24.11"; # should not be changed
                username = "thibautvas";
                homeDirectory = "${(if machine == "darwin" then "/Users" else "/home")}/${username}";
              };
            }
          ];
          extraSpecialArgs = {
            inherit self templates machine;
          };
        }
      );

      # exposed packages
      packages = builtins.mapAttrs (
        system: p:
        let
          impPkgs = p.appPkgs // p.bldPkgs;
          allPkgs = impPkgs // p.flkPkgs;
        in
        allPkgs
        // {
          imp = p.pkgs.symlinkJoin {
            name = "imp-wrapped";
            paths = builtins.attrValues impPkgs;
          };
          all = p.pkgs.symlinkJoin {
            name = "all-wrapped";
            paths = builtins.attrValues allPkgs;
          };
        }
      ) perSystem;

      apps = builtins.mapAttrs (
        system: p:
        let
          drvPkgs = p.appPkgs // p.flkPkgs;
          drvApps = builtins.mapAttrs (name: drv: {
            type = "app";
            program = "${drv}/bin/${drv.meta.mainProgram or name}";
          }) drvPkgs;
          localbinApps = lib.genAttrs p.bldPkgs.localbin.passthru.binaries (name: {
            type = "app";
            program = "${p.bldPkgs.localbin}/bin/${name}";
          });
        in
        drvApps // localbinApps
      ) perSystem;
    };
}
