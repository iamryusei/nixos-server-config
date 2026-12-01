# NixOS Server Config

The **NixOS** configuration with impermanence used by my homelab server.

## Table of Contents <!-- omit from toc -->

- [Features](#features)
- [About](#about)
- [Documentation](#documentation)

## Features

- ***Declarative***: the entire system, including the disk layout via **Disko**, is described in **Nix** files tracked in **Git**.
- ***Reproducible***: uses **Nix Flakes** to pin the exact version of every package and dependency, so each rebuild produces the same system.
- ***Impermanent***: uses **ZFS** to roll back the root filesystem to a blank snapshot on every boot.
- ***Isolated***: provides **Docker** to run applications and services without root privileges on the host.

## About

For my homelab server I wanted a setup that is completely declarative and reproducible, following the **IaC (Infrastructure as Code)**
approach: every package, component and application should be described in configuration files, rather than set up by
following written procedures and typing commands by hand.

To achieve this, my homelab server runs on [NixOS](https://nixos.org/) and all of its configuration files are kept in this
repository, so **Git** becomes the backup of the whole configuration. In addition, [Nix Flakes](https://wiki.nixos.org/wiki/Flakes)
pin every dependency to an exact version, so a reinstall, whether on the same machine or on a replacement, gives back exactly the same system.

Impermanence, as described by *Graham Christensen* in ["Erase your darlings"](https://grahamc.com/blog/erase-your-darlings),
means that every reboot wipes anything that is not part of the written configuration, so the files in this repository
remain the single source of truth. Data that must persist is kept in a few dedicated paths, which are backed-up in the
traditional way. Also, [Home Manager](https://github.com/nix-community/home-manager) extends the same declarative approach
to the user environment, including dotfiles and user-level packages.

Together, these choices turn every procedure into code that is easy to read and repeat, and make experimenting safe,
since a broken change can always be rolled back to a previous working configuration.

> **NOTE:** \
> Some of these configuration files are specific to my homelab hardware, such as the disk layout in `disko.nix`. \
> If you want to reuse this repository, feel free to fork it and adapt those files to your own machine before installing.

## Documentation

The following pages contain additional documentation about the usage and maintenance of this configuration:

- [**Install Guide**](./docs/01-install-guide/INSTALL-GUIDE.md): describes how to fresh install **NixOS** with this configuration on an
empty machine, using an interactive installer that runs with a single command.
- [**Development Guide**](./docs/02-development-guide/DEVELOPMENT-GUIDE.md): describes how to set up the development
  environment, a dev container with **Nix**, **nixfmt** and **nixd**, to edit this configuration from any operating system.
