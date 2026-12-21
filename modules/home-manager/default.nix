# All ai.nix Home Manager modules. Each app is opt-in: programs.<app>.enable.
self: {
  imports = [
    (import ./claude-desktop.nix self)
    (import ./codex-desktop.nix self)
  ];
}
