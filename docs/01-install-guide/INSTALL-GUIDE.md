# NixOS Installation <!-- UPDATE TITLE TO BE CONSISTENT WITH README.md -->

This guide describes how to install **NixOS 24.11 (Vicuna)** with the configuration of this repository, from a blank
disk to the first boot of the impermanent system. An interactive installer does all the work with a single command.
It works both on bare-metal machines and on virtual machines (for example on Proxmox).

## Table of Contents <!-- omit from toc -->

- [1. Prepare the installer](#1-prepare-the-installer)
- [2. Boot the installer](#2-boot-the-installer)
  - [Optional: Change the keyboard layout](#optional-change-the-keyboard-layout)
  - [Optional: Connect via SSH](#optional-connect-via-ssh)
- [3. Run the installer](#3-run-the-installer)
- [4. After the first boot](#4-after-the-first-boot)

## 1. Prepare the installer

<!-- TODO: specify that installer is for x86-64 -->

1. Download the minimal ISO image of **NixOS 24.11 (Vicuna)** from the
   [official channel](https://channels.nixos.org/nixos-24.11/latest-nixos-minimal-x86_64-linux.iso).
2. Write it to a USB drive (for example with [Rufus](https://rufus.ie) or [balenaEtcher](https://etcher.balena.io)).
3. Plug the USB drive into the machine from the USB drive.
<!-- TODO: specify which machine to plug it into, and that it then has to boot into USB drive (are 2 separate steps) suggest in another line that if it does not boot use boot selector with F11 or something else and that this depends on the machine -->

## 2. Boot the installer

Once the installer boots select the following

![image](media/02-nixos-installer.png)

and wait for it to load and have its shell ready

![image](media/03-nixos-installer.png)

### Optional: Change the keyboard layout

```shell
sudo loadkeys it                                     # (optional) switch to your keyboard layout
```

### Optional: Connect via SSH

The installer can be used from its own console, but continuing from another computer via SSH makes it possible to
copy and paste the command of this guide. On the installer console:

```shell
passwd                                               # set a temporary password for the "nixos" user
ip -brief addr                                       # find the IP address of the machine
```

Then, from the other computer log in with the user "nixos" and the password you just setu up

```shell
ssh nixos@<ip-address>
```

If the connection is refused, start the SSH server on the installer with `sudo systemctl start sshd`.

<!--
### (Optional) WIFI
> $ ifconfig # to check the NIC \
> $ wpa_passphrase "\$YOUR_SSID" "\$YOUR_PASSWORD" > /tmp/wpa_supplicant.conf \
> $ wpa_supplicant -B -i interface_name -c /tmp/wpa_supplicant.conf
-->

## 3. Run the installer

> **WARNING:** \
> The installer erases all the disks declared in `nixos/disko.nix`. It shows them and asks to confirm before erasing
> anything. If the disks of the machine are different, update `disko.nix` in the repository first.

On the installer (console or SSH), run:

```shell
sudo nix --extra-experimental-features "nix-command flakes" run "github:iamryusei/nixos-server-config?dir=nixos#install"
```

Nix downloads the repository and runs its installer, [`scripts/install.sh`](../../scripts/install.sh),
which explains each step on screen while it runs. It asks only three things: to confirm the erasing of the disks, the
passwords of the users, and whether to reboot at the end. To see all the steps before starting, add `-- --help` at the
end of the command.

If a step fails, the installer stops and shows the error: fix the cause, then run the command again. The full output
is saved to `/tmp/nixos-server-install.log`.

## 4. After the first boot

Remove the USB drive, so that the machine boots the installed system. The installed system has a different SSH host
key than the installer, so remove the old one from the other computer before connecting:

```shell
ssh-keygen -R <ip-address>
ssh <user>@<ip-address>
```

On the server, check that both pools are imported and healthy, and that the persistent paths are mounted:

```shell
zpool status
findmnt /etc/nixos
findmnt /storage
```

Test impermanence: a file created in the root filesystem must disappear after a reboot.

```shell
sudo touch /impermanence-test
sudo reboot
ls /impermanence-test   # after the reboot: "No such file or directory"
```

Finally, the installer committed the files specific to this machine (`hardware-configuration.nix`, `machine.nix` and
`flake.lock`) in `/etc/nixos`. Push them, so that the repository describes this machine:

```shell
cd /etc/nixos
sudo git log -1 --stat
```

<!-- TODO: verify how to push from the server (credentials) -->
