# Development Guide

This guide describes how to set up the environment used to edit this configuration. Nix and its tools do not run
natively on Windows, so they are provided by a **dev container**: a Docker container in which Visual Studio Code opens
the repository, with all the tools already installed.

## Requirements

- [Docker Desktop](https://www.docker.com/products/docker-desktop/), running.
- [Visual Studio Code](https://code.visualstudio.com) with the
  [Dev Containers](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers) extension.
  VS Code suggests it when the repository is opened, since it is one of the recommended extensions.

## Open the repository in the container

1. Open the repository folder in VS Code.
2. Run **Dev Containers: Reopen in Container** from the Command Palette (`F1`), or click **Reopen in Container** in
   the notification that appears when the folder is opened.

The first time, the container is built: Nix, the tools and the extensions are installed, which takes a few minutes.
The following times it opens in a few seconds. To go back to the local folder, run
**Dev Containers: Reopen Folder Locally**.

## Tools

| Tool | Purpose |
| --- | --- |
| **Nix** | Evaluates and builds the configuration, with flakes enabled. |
| **nixfmt** | The official Nix formatter: `.nix` files are formatted automatically on save. |
| **nixd** | The Nix language server: shows errors, completions and documentation while editing `.nix` files. |

**nixfmt** and **nixd** are installed from the same NixOS release used by the configuration (`nixos-24.11`).

## Formatting

The `.nix` files are formatted automatically on save. To format all of them, or only check that they are already
formatted, run from the terminal of the container:

```shell
nixfmt nixos/*.nix
nixfmt --check nixos/*.nix
```

## Updating the container

When the configuration moves to a newer NixOS release, update the `nixos-24.11` branch in
`.devcontainer/devcontainer.json` as well, then run **Dev Containers: Rebuild Container** to install the new versions
of the tools.
