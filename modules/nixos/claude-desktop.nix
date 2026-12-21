# ai.nix module for NixOS
# This module installs the Claude Desktop application and its dependencies, and optionally installs QEMU and loads the vsock kernel module for Cowork support.
# General Public License v3.0 or later (GPL-3.0-or-later)
self:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.claude-desktop;
in
{
  options.programs.claude-desktop = {
    enable = lib.mkEnableOption "Claude Desktop";

    package = lib.mkOption {
      type = lib.types.package;
      default =
        self.packages.${pkgs.stdenv.hostPlatform.system}.claude-desktop
          or (throw "ai.nix only supports x86_64-linux and aarch64-linux");
      defaultText = lib.literalExpression "ai-nix.packages.\${system}.claude-desktop";
      description = "The Claude Desktop package to install.";
    };

    cowork.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Install QEMU and load the vsock kernel module, which Cowork needs to
        run its virtual machine. Your CPU must support virtualisation (KVM).
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ] ++ lib.optional cfg.cowork.enable pkgs.qemu_kvm;

    boot.kernelModules = lib.mkIf cfg.cowork.enable [ "vhost_vsock" ];
  };
}
