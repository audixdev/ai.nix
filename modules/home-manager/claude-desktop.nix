# ai.nix module for Home Manager
# This module installs the Claude Desktop application for a single user, and optionally installs QEMU for Cowork support.
# Home Manager cannot load kernel modules: Cowork also needs `vhost_vsock`, which must be loaded system-wide.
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
        Install QEMU, which Cowork needs to run its virtual machine. Your CPU
        must support virtualisation (KVM). Cowork also needs the `vhost_vsock`
        kernel module, which Home Manager cannot load: on NixOS, add it to
        `boot.kernelModules`; on other distributions, load it with modprobe.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ] ++ lib.optional cfg.cowork.enable pkgs.qemu_kvm;
  };
}
