# ai.nix module for NixOS
# This module installs the ChatGPT / Codex desktop application for all users.
# General Public License v3.0 or later (GPL-3.0-or-later)
self:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.codex-desktop;
in
{
  options.programs.codex-desktop = {
    enable = lib.mkEnableOption "the ChatGPT / Codex desktop app";

    package = lib.mkOption {
      type = lib.types.package;
      default =
        self.packages.${pkgs.stdenv.hostPlatform.system}.codex-desktop
          or (throw "ai.nix only supports x86_64-linux and aarch64-linux");
      defaultText = lib.literalExpression "ai-nix.packages.\${system}.codex-desktop";
      description = "The ChatGPT / Codex desktop package to install.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];
  };
}
