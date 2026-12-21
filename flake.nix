{
  description = "Claude Desktop for NixOS (unofficial)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;

      # One entry per architecture Anthropic publishes a .deb for.
      systems = builtins.attrNames (lib.importJSON ./packages/claude-desktop/hashes.json).sources;

      forAllSystems =
        f:
        lib.genAttrs systems (
          system:
          f rec {
            inherit system;

            # Claude Desktop is unfree. Allow just this package, so users don't
            # have to set allowUnfree themselves.
            pkgs = import nixpkgs {
              inherit system;
              config.allowUnfreePredicate =
                pkg:
                builtins.elem (lib.getName pkg) [
                  "claude-desktop"
                  "claude-desktop-unwrapped"
                ];
            };

            claude-desktop = pkgs.callPackage ./packages/claude-desktop/package.nix { };
          }
        );
    in
    {
      packages = forAllSystems (
        { claude-desktop, ... }:
        {
          inherit claude-desktop;
          default = claude-desktop;
        }
      );

      nixosModules.default = import ./modules/claudenix.nix self;

      homeModules.default = import ./modules/home-manager.nix self;

      apps = forAllSystems (
        { pkgs, ... }:
        {
          update = {
            type = "app";
            program = lib.getExe (
              pkgs.writeShellScriptBin "claudenix-update" ''
                exec ${pkgs.python3}/bin/python3 ${./packages/claude-desktop/update.py} "$@"
              ''
            );
            meta.description = "Update hashes.json to the latest Claude Desktop release";
          };
        }
      );

      formatter = forAllSystems ({ pkgs, ... }: pkgs.nixfmt-tree);

      checks = forAllSystems (
        {
          system,
          pkgs,
          claude-desktop,
        }:
        {
          # Evaluate a minimal NixOS system with the module enabled, so option or
          # config mistakes in the module fail `nix flake check`.
          module =
            let
              nixos = lib.nixosSystem {
                inherit system;
                modules = [
                  self.nixosModules.default
                  {
                    programs.claudenix.enable = true;
                    boot.loader.grub.enable = false;
                    fileSystems."/" = {
                      device = "nodev";
                      fsType = "tmpfs";
                    };
                    system.stateVersion = "25.11";
                  }
                ];
              };
              inherit (nixos) config;
            in
            assert builtins.elem claude-desktop config.environment.systemPackages;
            assert builtins.elem "vhost_vsock" config.boot.kernelModules;
            pkgs.runCommand "claudenix-module-check" { } ''
              # Force the whole system to evaluate, without building it.
              echo ${builtins.unsafeDiscardStringContext config.system.build.toplevel.drvPath} > $out
            '';

          # Evaluate the Home Manager module against a stub of the one option it
          # sets, so mistakes fail `nix flake check` without depending on Home
          # Manager itself.
          home-manager-module =
            let
              hm = lib.evalModules {
                specialArgs = { inherit pkgs; };
                modules = [
                  self.homeModules.default
                  {
                    options.home.packages = lib.mkOption {
                      type = lib.types.listOf lib.types.package;
                      default = [ ];
                    };
                    config.programs.claudenix.enable = true;
                  }
                ];
              };
              inherit (hm) config;
            in
            assert builtins.elem claude-desktop config.home.packages;
            assert builtins.elem pkgs.qemu_kvm config.home.packages;
            pkgs.runCommand "claudenix-home-manager-module-check" { } ''
              echo ok > $out
            '';
        }
      );
    };
}
