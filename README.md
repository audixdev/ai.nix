<p align="center">
  <img src="assets/logo.svg" alt="ai.nix logo" width="128">
</p>

<h1 align="center">ai.nix</h1>

<p align="center">
  <a href="https://github.com/audixdev/ai.nix/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/audixdev/ai.nix/ci.yml?branch=main&label=CI&logo=github" alt="CI"></a>
  <a href="https://wiki.nixos.org/wiki/Flakes"><img src="https://img.shields.io/badge/nix-flake-5277C3?logo=nixos&logoColor=white" alt="Nix flake"></a>
  <img src="https://img.shields.io/badge/platforms-x86__64%20%7C%20aarch64-informational" alt="Platforms: x86_64, aarch64">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/audixdev/ai.nix" alt="License: GPL-3.0"></a>
</p>

<p align="center">
  AI desktop apps for NixOS, packaged from the vendors' official Linux <code>.deb</code> files:
  <b>Claude Desktop</b> and <b>ChatGPT / Codex Desktop</b>.
</p>

> [!NOTE]
> This is an unofficial project and is not affiliated with Anthropic or OpenAI.
> Both apps are proprietary software; this repository contains no vendor code or
> binaries, only the instructions to download and run them.
> ai.nix replaces [ClaudeNix](https://github.com/audixdev/ClaudeNix).

## Features

- **Up to date:** new releases are checked for several times a day.
- **Two architectures:** `x86_64-linux` and `aarch64-linux`.
- **NixOS and Home Manager modules:** one line per app, each opt-in.
- **Cowork support (Claude):** QEMU and firmware are set up for you.
- **No `allowUnfree` needed:** the flake allows just these packages.

| App | Package | Option |
|---|---|---|
| Claude Desktop | `claude-desktop` | `programs.claude-desktop` |
| ChatGPT / Codex Desktop | `codex-desktop` | `programs.codex-desktop` |

## Quick start

Try them without installing (needs flakes enabled):

```bash
nix run github:audixdev/ai.nix#claude-desktop
```

```bash
nix run github:audixdev/ai.nix#codex-desktop
```

## Install

### NixOS

Add the input to your `flake.nix`, and pass `inputs` on to your modules:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    ai-nix.url = "github:audixdev/ai.nix";
  };

  outputs = { nixpkgs, ... }@inputs: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      specialArgs = { inherit inputs; };
      modules = [ ./configuration.nix ];
    };
  };
}
```

Then in `configuration.nix` (or any other module):

```nix
{ inputs, ... }:
{
  imports = [ inputs.ai-nix.nixosModules.default ];

  programs.claude-desktop.enable = true;
  programs.codex-desktop.enable = true;
}
```

Rebuild, and the apps show up in your application menu. To import only one app,
use `inputs.ai-nix.nixosModules.claude-desktop` or
`inputs.ai-nix.nixosModules.codex-desktop`.

### Home Manager

To install for your user only, import the Home Manager module instead. Pass
`inputs` on with `extraSpecialArgs` (standalone Home Manager) or
`home-manager.extraSpecialArgs` (Home Manager as a NixOS module), then:

```nix
{ inputs, ... }:
{
  imports = [ inputs.ai-nix.homeModules.default ];

  programs.claude-desktop.enable = true;
  programs.codex-desktop.enable = true;
}
```

It takes the same options as the NixOS module. Home Manager cannot load kernel
modules, so for Claude's Cowork also load `vhost_vsock` system-wide: on NixOS,
set `boot.kernelModules = [ "vhost_vsock" ];`; elsewhere, run
`sudo modprobe vhost_vsock` (add it to `/etc/modules-load.d/` to keep it
across reboots).

## Options

| Option | Default | Description |
|---|---|---|
| `programs.claude-desktop.enable` | `false` | Install Claude Desktop. |
| `programs.claude-desktop.cowork.enable` | `true` | Install QEMU and load `vhost_vsock` for Cowork (Home Manager: QEMU only, see above). Needs a CPU with virtualisation (KVM). Set to `false` to save disk space. |
| `programs.claude-desktop.package` | this flake's package | Override the package. |
| `programs.codex-desktop.enable` | `false` | Install ChatGPT / Codex Desktop. |
| `programs.codex-desktop.package` | this flake's package | Override the package. |

To always pass extra flags to an app:

```nix
programs.codex-desktop.package =
  inputs.ai-nix.packages.${pkgs.stdenv.hostPlatform.system}.codex-desktop.override {
    commandLineArgs = "--ozone-platform=x11";
  };
```

## Updating

On your system, pull the latest versions and rebuild:

```bash
nix flake update ai-nix
```

```bash
sudo nixos-rebuild switch --flake .
```

Or, with standalone Home Manager:

```bash
home-manager switch --flake .
```

## Troubleshooting

**The window is blurry, blank or misbehaves on Wayland.** Try running it through
XWayland with the `--ozone-platform=x11` flag shown under [Options](#options).

**Claude: signing in doesn't return to the app.** Sign-in uses a `claude://`
link, which is registered by the desktop entry. Install through one of the
modules rather than `nix run`, then log out and back in. Codex uses a `codex://`
link in the same way.

**Claude: Cowork doesn't start.** Check that both devices exist:

```bash
ls -l /dev/kvm /dev/vhost-vsock
```

If `/dev/kvm` is missing, enable virtualisation in your BIOS/UEFI. If
`/dev/vhost-vsock` is missing, load the `vhost_vsock` kernel module (see
[Home Manager](#home-manager)).

Still stuck? [Open an issue](https://github.com/audixdev/ai.nix/issues) with
your architecture, desktop environment and the output of running
`claude-desktop` or `codex-desktop` in a terminal.

## Maintaining

One [update workflow](.github/workflows/update.yml) checks both vendors' APT
repositories four times a day. Each app is updated, built and committed on its
own, so one that fails to build does not hold back the other. When any app has a
new version, it publishes a single dated release (`v2026.12.21`) whose notes list
both apps, marking what is **new** and what is unchanged. If the updater fails
several runs in a row, it opens an issue, and closes it again after a good run.

The [CI workflow](.github/workflows/ci.yml) runs on pushes to `main` and on
pull requests. It checks formatting, runs the flake checks and builds both
packages on both architectures. To do the same checks locally:

```bash
nix fmt -- --ci
```

```bash
nix flake check
```

To run an update by hand, from the repository root:

```bash
nix run .#update-claude-desktop
```

```bash
nix run .#update-codex-desktop
```

The update workflow only updates the apps. Update `nixpkgs` now and then too:

```bash
nix flake update
```

| File | Purpose |
|---|---|
| `flake.nix` | Flake outputs and checks |
| `modules/nixos/` | The `programs.*` NixOS modules |
| `modules/home-manager/` | The `programs.*` Home Manager modules |
| `packages/<app>/package.nix` | How the `.deb` is turned into a Nix package |
| `packages/<app>/hashes.json` | Pinned version, and a URL and hash per architecture |
| `packages/<app>/update.py` | Updates `hashes.json` from the vendor's APT index |
| `.github/workflows/` | CI and the automatic updater |
| `.github/scripts/` | Release notes and issue helpers for the updater |

## License

The packaging code in this repository is licensed under the
[GPL-3.0](LICENSE). This does not cover Claude Desktop or ChatGPT / Codex
Desktop themselves.
