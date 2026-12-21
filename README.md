<p align="center">
  <img src="assets/logo.svg" alt="ClaudeNix logo" width="128">
</p>

<h1 align="center">ClaudeNix</h1>

<p align="center">
  <a href="https://github.com/audixdev/ClaudeNix/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/audixdev/ClaudeNix/ci.yml?branch=main&label=CI&logo=github" alt="CI"></a>
  <a href="https://github.com/audixdev/ClaudeNix/releases/latest"><img src="https://img.shields.io/github/v/release/audixdev/ClaudeNix?label=Claude%20Desktop&color=d97757" alt="Claude Desktop version"></a>
  <a href="https://wiki.nixos.org/wiki/Flakes"><img src="https://img.shields.io/badge/nix-flake-5277C3?logo=nixos&logoColor=white" alt="Nix flake"></a>
  <img src="https://img.shields.io/badge/platforms-x86__64%20%7C%20aarch64-informational" alt="Platforms: x86_64, aarch64">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/audixdev/ClaudeNix" alt="License: GPL-3.0"></a>
</p>

<p align="center">
  Claude Desktop for NixOS, packaged from Anthropic's official Linux <code>.deb</code>.
</p>

<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="#install">Install</a> ·
  <a href="#options">Options</a> ·
  <a href="#updating">Updating</a> ·
  <a href="#troubleshooting">Troubleshooting</a>
</p>

> [!NOTE]
> This is an unofficial project and is not affiliated with Anthropic. Claude
> Desktop is proprietary software; this repository contains no Anthropic code or
> binaries, only the instructions to download and run them.

## Features

- **Up to date:** new releases are checked for several times a day.
- **Two architectures:** `x86_64-linux` and `aarch64-linux`.
- **NixOS and Home Manager modules:** one line to enable.
- **Cowork support:** QEMU and firmware are set up for you.
- **No `allowUnfree` needed:** the flake allows just this package.

## Quick start

Try it without installing (needs flakes enabled):

```bash
nix run github:audixdev/ClaudeNix
```

## Install

### NixOS

Add the input to your `flake.nix`, and pass `inputs` on to your modules:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    claudenix.url = "github:audixdev/ClaudeNix";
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
  imports = [ inputs.claudenix.nixosModules.default ];

  programs.claudenix.enable = true;
}
```

Rebuild, and Claude shows up in your application menu.

### Home Manager

To install Claude for your user only, import the Home Manager module instead.
Pass `inputs` on with `extraSpecialArgs` (standalone Home Manager) or
`home-manager.extraSpecialArgs` (Home Manager as a NixOS module), then:

```nix
{ inputs, ... }:
{
  imports = [ inputs.claudenix.homeModules.default ];

  programs.claudenix.enable = true;
}
```

It takes the same options as the NixOS module. Home Manager cannot load kernel
modules, so for Cowork also load `vhost_vsock` system-wide: on NixOS, set
`boot.kernelModules = [ "vhost_vsock" ];`; elsewhere, run
`sudo modprobe vhost_vsock` (add it to `/etc/modules-load.d/` to keep it
across reboots).

## Options

| Option | Default | Description |
|---|---|---|
| `programs.claudenix.enable` | `false` | Install Claude Desktop. |
| `programs.claudenix.cowork.enable` | `true` | Install QEMU and load `vhost_vsock` for Cowork (Home Manager: QEMU only, see above). Needs a CPU with virtualisation (KVM). Set to `false` to save disk space. |
| `programs.claudenix.package` | this flake's package | Override the package. |

To always pass extra flags to the app:

```nix
programs.claudenix.package =
  inputs.claudenix.packages.${pkgs.stdenv.hostPlatform.system}.default.override {
    commandLineArgs = "--ozone-platform=x11";
  };
```

## Updating

On your system, pull the latest version and rebuild:

```bash
nix flake update claudenix
```

```bash
sudo nixos-rebuild switch --flake .
```

Or, with standalone Home Manager:

```bash
home-manager switch --flake .
```

To stay on a particular version, point the input at a
[release](https://github.com/audixdev/ClaudeNix/releases) tag:

```nix
claudenix.url = "github:audixdev/ClaudeNix/v<version>";
```

## Troubleshooting

**The window is blurry, blank or misbehaves on Wayland.** Try running it through
XWayland with the `--ozone-platform=x11` flag shown under [Options](#options).

**Signing in doesn't return to the app.** Sign-in uses a `claude://` link, which
is registered by the desktop entry. Install through one of the modules rather
than `nix run`, then log out and back in.

**Cowork doesn't start.** Check that both devices exist:

```bash
ls -l /dev/kvm /dev/vhost-vsock
```

If `/dev/kvm` is missing, enable virtualisation in your BIOS/UEFI. If
`/dev/vhost-vsock` is missing, load the `vhost_vsock` kernel module (see
[Home Manager](#home-manager)).

Still stuck? [Open an issue](https://github.com/audixdev/ClaudeNix/issues) with
your architecture, desktop environment and the output of running
`claude-desktop` in a terminal.

## Maintaining

A [GitHub Actions workflow](.github/workflows/update.yml) checks Anthropic's APT
repository four times a day. When a new release is out for every architecture, it
updates `packages/claude-desktop/hashes.json`,
checks that the package still builds, and pushes the commit. It also publishes a
[release](https://github.com/audixdev/ClaudeNix/releases) for each new version.

A second [workflow](.github/workflows/ci.yml) runs on pushes to `main` and on
pull requests. It checks formatting, runs the flake checks and builds the package
on both architectures. To do the same checks locally:

```bash
nix fmt -- --ci
```

```bash
nix flake check
```

To run the update by hand, open **Actions → Update Claude Desktop → Run workflow** on
GitHub. Or locally, from the repository root:

```bash
nix run .#update
```

The update workflow only updates Claude Desktop. Update `nixpkgs` now and then too:

```bash
nix flake update
```

| File | Purpose |
|---|---|
| `flake.nix` | Flake outputs and checks |
| `modules/claudenix.nix` | The `programs.claudenix` NixOS module |
| `modules/home-manager.nix` | The `programs.claudenix` Home Manager module |
| `packages/claude-desktop/package.nix` | How the `.deb` is turned into a Nix package |
| `packages/claude-desktop/hashes.json` | Pinned version, and a URL and hash per architecture |
| `packages/claude-desktop/update.py` | Updates `packages/claude-desktop/hashes.json` |
| `.github/workflows/` | CI and the automatic updater |

## License

The packaging code in this repository is licensed under the
[GPL-3.0](LICENSE). This does not cover Claude Desktop itself.# ai.nix
