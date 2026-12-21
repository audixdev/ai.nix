{
  description = "AI desktop apps for NixOS: Claude Desktop and ChatGPT/Codex Desktop (unofficial)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;

      # One entry per architecture both vendors publish a .deb for.
      systemsOf = app: builtins.attrNames (lib.importJSON ./packages/${app}/hashes.json).sources;
      systems = lib.intersectLists (systemsOf "claude-desktop") (systemsOf "codex-desktop");

      forAllSystems =
        f:
        lib.genAttrs systems (
          system:
          f rec {
            inherit system;

            # Both apps are unfree. Allow just these packages, so users don't
            # have to set allowUnfree themselves.
            pkgs = import nixpkgs {
              inherit system;
              config.allowUnfreePredicate =
                pkg:
                builtins.elem (lib.getName pkg) [
                  "claude-desktop"
                  "claude-desktop-unwrapped"
                  "codex-desktop"
                ];
            };

            claude-desktop = pkgs.callPackage ./packages/claude-desktop/package.nix { };
            codex-desktop = pkgs.callPackage ./packages/codex-desktop/package.nix { };
          }
        );

      updater = pkgs: app: {
        type = "app";
        program = lib.getExe (
          pkgs.writeShellScriptBin "update-${app}" ''
            exec ${pkgs.python3}/bin/python3 ${./packages/${app}/update.py} "$@"
          ''
        );
        meta.description = "Update ${app} hashes.json to the latest release";
      };
    in
    {
      packages = forAllSystems (
        { claude-desktop, codex-desktop, ... }:
        {
          inherit claude-desktop codex-desktop;
          default = claude-desktop;
        }
      );

      nixosModules = {
        default = import ./modules/nixos/default.nix self;
        claude-desktop = import ./modules/nixos/claude-desktop.nix self;
        codex-desktop = import ./modules/nixos/codex-desktop.nix self;
      };

      homeModules = {
        default = import ./modules/home-manager/default.nix self;
        claude-desktop = import ./modules/home-manager/claude-desktop.nix self;
        codex-desktop = import ./modules/home-manager/codex-desktop.nix self;
      };

      apps = forAllSystems (
        { pkgs, ... }:
        {
          update-claude-desktop = updater pkgs "claude-desktop";
          update-codex-desktop = updater pkgs "codex-desktop";
        }
      );

      formatter = forAllSystems ({ pkgs, ... }: pkgs.nixfmt-tree);

      checks = forAllSystems (
        {
          system,
          pkgs,
          claude-desktop,
          codex-desktop,
        }:
        {
          # Evaluate a minimal NixOS system with the modules enabled, so option or
          # config mistakes in the modules fail `nix flake check`.
          module =
            let
              nixos = lib.nixosSystem {
                inherit system;
                modules = [
                  self.nixosModules.default
                  {
                    programs.claude-desktop.enable = true;
                    programs.codex-desktop.enable = true;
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
            assert builtins.elem codex-desktop config.environment.systemPackages;
            assert builtins.elem "vhost_vsock" config.boot.kernelModules;
            pkgs.runCommand "ai-nix-module-check" { } ''
              # Force the whole system to evaluate, without building it.
              echo ${builtins.unsafeDiscardStringContext config.system.build.toplevel.drvPath} > $out
            '';

          # Evaluate the Home Manager modules against a stub of the one option they
          # set, so mistakes fail `nix flake check` without depending on Home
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
                    config.programs.claude-desktop.enable = true;
                    config.programs.codex-desktop.enable = true;
                  }
                ];
              };
              inherit (hm) config;
            in
            assert builtins.elem claude-desktop config.home.packages;
            assert builtins.elem codex-desktop config.home.packages;
            assert builtins.elem pkgs.qemu_kvm config.home.packages;
            pkgs.runCommand "ai-nix-home-manager-module-check" { } ''
              echo ok > $out
            '';
        }
      );
    };
}
