# shellcheck shell=bash
#
# Installer of this NixOS configuration: see usage() below, also printed by "--help".
#
# Built by nixos/flake.nix into its "install" app, which adds the shebang, "set -o errexit -o nounset
# -o pipefail" and the tools it needs. To test the help without building it: bash scripts/install.sh --help

readonly REPO_URL="${REPO_URL:-https://github.com/iamryusei/nixos-server-config.git}"
readonly REPO_REV="${REPO_REV:-${INSTALLER_REV:-}}"
readonly REPO_DIR=/tmp/nixos-server-config
readonly FLAKE="$REPO_DIR/nixos#nixos-server"
readonly CONFIG="$REPO_DIR/nixos#nixosConfigurations.nixos-server.config"
readonly TARGET=/mnt
readonly TARGET_REPO_DIR="$TARGET/persistence/etc/nixos"
readonly LOG=/tmp/nixos-server-install.log
readonly TOTAL_STEPS=9

usage() {
  cat <<'EOF'
Usage: nixos-server-install [--help]

Installs NixOS with the configuration of github.com/iamryusei/nixos-server-config on this machine.
ALL DATA on the disks declared in nixos/disko.nix is erased: you are asked to confirm first.

Boot the machine from the NixOS 24.11 minimal installer ISO (x86_64), connect it to the internet, then run:

  sudo nix --extra-experimental-features "nix-command flakes" run "github:iamryusei/nixos-server-config?dir=nixos#install"

Steps (each one is explained on screen while it runs):
  1. Check the environment: root, NixOS installer, UEFI boot mode.
  2. Download the configuration (same commit as this installer) to /tmp/nixos-server-config.
  3. Generate the machine-specific files: hardware-configuration.nix and machine.nix (random ZFS host ID).
  4. Check that the configuration builds, before touching the disks.
  5. Erase the disks declared in disko.nix, partition them and create the ZFS pools.   (asks to confirm)
  6. Copy the configuration and the machine ID to /persistence on the new system.
  7. Create the secrets declared in secrets.nix, such as the user passwords.          (asks for them)
  8. Install NixOS, commit the machine-specific files, unmount and export the pools.
  9. Reboot into the new system.                                                       (asks to confirm)

If a step fails, fix the cause and run the installer again: it starts over from step 1.
The output is saved to /tmp/nixos-server-install.log, then to /var/log on the new system.

Environment variables, for testing:
  REPO_URL  Git repository to install (default: the GitHub repository above).
  REPO_REV  Commit to install (default: the commit of this installer, or the latest one if unknown).
EOF
}

# ---------------------------------------------------------------------------------------------------------------------
# Helpers

current_step=0

nix() { command nix --extra-experimental-features "nix-command flakes" "$@"; }

step() {
  current_step=$1
  printf '\n\033[1m==> [%s/%s] %s\033[0m\n' "$1" "$TOTAL_STEPS" "$2"
}

# Prints each argument as an indented line.
info() { printf '    %s\n' "$@"; }

warn() { printf '\033[33mWARNING:\033[0m %s\n' "$*" >&2; }

die() {
  printf '\033[31mERROR:\033[0m %s\n' "$*" >&2
  exit 1
}

# Stops on a user's choice, without the "installation stopped" message.
cancel() {
  info "Installation cancelled."
  current_step=0
  exit 1
}

confirm() {
  local answer
  read -r -p "$1 [y/N] " answer
  [[ $answer == [yY] || $answer == [yY][eE][sS] ]]
}

# Asks for a secret twice without showing it, and prints it on stdout, to be captured with $(...).
read_secret() {
  local first second
  while true; do
    read -r -s -p "    $1: " first
    echo >&2
    if [[ -z $first ]]; then
      warn "It cannot be empty, try again."
      continue
    fi
    read -r -s -p "    $1 (again): " second
    echo >&2
    if [[ $first == "$second" ]]; then
      break
    fi
    warn "The two entries do not match, try again."
  done
  printf '%s' "$first"
}

on_exit() {
  local status=$?
  if ((status != 0 && current_step > 0)); then
    printf '\nInstallation stopped at step %s/%s. Full output: %s\n' "$current_step" "$TOTAL_STEPS" "$LOG" >&2
    printf 'Fix the cause, then run the installer again: it starts over from step 1.\n' >&2
  fi
}

# ---------------------------------------------------------------------------------------------------------------------
# Main

case "${1:-}" in
  "") ;;
  -h | --help)
    usage
    exit 0
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac

# Everything printed from now on is also saved to the log (passwords are never printed).
exec > >(tee -a "$LOG") 2>&1
trap on_exit EXIT
printf '\nNixOS installer for nixos-server - %s\n' "$(date)"

# ----------------------------------------------------------------------------------------------------------------------
step 1 "Check the environment"

if ((EUID != 0)); then
  die "Run the installer as root: prefix the command with sudo."
fi
if [[ ! -e /etc/NIXOS ]] || ! command -v nixos-install >/dev/null; then
  die "Run the installer from the NixOS installer ISO."
fi
if [[ ! -d /iso ]]; then
  warn "This does not look like the NixOS installer ISO (there is no /iso), but like an installed system."
  confirm "Continue anyway?" || cancel
fi
if [[ -d /sys/firmware/efi ]]; then
  info "Boot mode: UEFI."
else
  warn "The installer was booted in BIOS (legacy) mode, but the configuration installs GRUB for UEFI" \
    "(boot.loader.grub.efiSupport in configuration.nix). Boot the installer in UEFI mode, or change the configuration."
  confirm "Continue anyway?" || cancel
fi

# ----------------------------------------------------------------------------------------------------------------------
step 2 "Download the configuration"

info "From $REPO_URL to $REPO_DIR, a working copy completed in the next steps."
rm -rf "$REPO_DIR"
git clone --quiet "$REPO_URL" "$REPO_DIR"
if [[ -n $REPO_REV ]]; then
  git -C "$REPO_DIR" reset --quiet --hard "$REPO_REV"
  info "Commit: $REPO_REV (the same as this installer)."
else
  info "Commit: $(git -C "$REPO_DIR" rev-parse HEAD) (the latest one)."
fi

# ----------------------------------------------------------------------------------------------------------------------
step 3 "Generate the machine-specific files"

info "hardware-configuration.nix: kernel modules and other settings detected on this machine. The filesystems are" \
  "left out, because disko.nix declares them."
nixos-generate-config --no-filesystems --show-hardware-config >"$REPO_DIR/nixos/hardware-configuration.nix"

host_id=$(od -A n -N 4 -t x4 /dev/urandom | tr -d ' \n')
info "machine.nix: ZFS host ID $host_id (random). ZFS records it in the pools, to recognize the machine they belong to."
cat >"$REPO_DIR/nixos/machine.nix" <<EOF
# File: /etc/nixos/machine.nix
#
# Values specific to the machine this configuration is installed on, written by the installer (scripts/install.sh).
{
  # Random 8-character hex ID that ZFS uses to recognize the pools of this machine.
  networking.hostId = "$host_id";
}
EOF

# Flakes only see the files tracked by Git.
git -C "$REPO_DIR" add --all

# ----------------------------------------------------------------------------------------------------------------------
step 4 "Check the configuration"

info "Evaluates the whole configuration, so that any error shows up now, before the disks are erased."
nix eval --raw "$CONFIG.system.build.toplevel.drvPath" >/dev/null
# The evaluation creates flake.lock if the repository has none: it pins the versions of the inputs.
git -C "$REPO_DIR" add --all

disks=$(nix eval --json "$CONFIG.disko.devices.disk" --apply 'builtins.mapAttrs (_: disk: disk.device)')
pools=$(nix eval --json "$CONFIG.disko.devices.zpool" --apply 'builtins.attrNames' | jq -r '.[]')
secrets=$(nix eval --json "$CONFIG.secrets")
keymap=$(nix eval --raw "$CONFIG.console.keyMap")
info "The configuration is valid."

# ----------------------------------------------------------------------------------------------------------------------
step 5 "Erase the disks and create the ZFS pools"

info "disko.nix declares these disks, with their current content:"
missing=0
while IFS=$'\t' read -r name device; do
  echo
  info "$name: $device"
  if [[ -e $device ]]; then
    lsblk --output NAME,SIZE,TYPE,FSTYPE,LABEL,MOUNTPOINT "$device" | sed 's/^/      /'
  else
    warn "This disk does not exist on this machine."
    missing=1
  fi
done < <(jq -r 'to_entries[] | [.key, .value] | @tsv' <<<"$disks")

if ((missing)); then
  echo
  info "Disks of this machine (paths that never change between boots, as ZFS recommends):"
  for id in /dev/disk/by-id/*; do
    if [[ -e $id && $id != *-part* ]]; then
      printf '      %-70s %s\n' "$id" "$(lsblk --nodeps --noheadings --output SIZE,MODEL "$id")"
    fi
  done
  die "Set the right disk paths (device = ...) in nixos/disko.nix, push the change, then run the installer again."
fi

echo
warn "ALL DATA on the disks above will be permanently erased."
read -r -p 'Type "erase" to continue, anything else to cancel: ' answer
[[ $answer == erase ]] || cancel

info "Releasing the disks: unmounting $TARGET, exporting the ZFS pools and deactivating the LVM volumes left by" \
  "a previous run or installation (e.g. Proxmox), otherwise disko cannot erase the disks."
if mountpoint -q "$TARGET"; then
  umount -R "$TARGET"
fi
zpool export -a
if command -v vgchange >/dev/null; then
  vgchange --activate n >/dev/null || true
fi

if command -v zgenhostid >/dev/null; then
  info "Setting the host ID $host_id on the installer as well, so that the pools are created with it."
  rm -f /etc/hostid # On the installer, it is a read-only link to the Nix store.
  zgenhostid -f "$host_id"
fi

info "Running disko: it erases and partitions the disks, creates the ZFS pools and datasets, takes the empty" \
  "main/root@blank snapshot (restored at every boot by impermanence) and mounts everything on $TARGET."
disko --mode destroy,format,mount --yes-wipe-all-disks --flake "$FLAKE"

for pool in $pools; do
  zpool list "$pool" >/dev/null || die "The ZFS pool $pool was not created."
done
# The snapshot restored at every boot, see boot.initrd.postResumeCommands in configuration.nix.
zfs list -t snapshot main/root@blank >/dev/null || die "The snapshot main/root@blank was not created."
echo
zfs list -o name,used,avail,mountpoint | sed 's/^/      /'

# ----------------------------------------------------------------------------------------------------------------------
step 6 "Copy the configuration to the new system"

info "The configuration goes to /persistence/etc/nixos, which impermanence shows as /etc/nixos on the server." \
  "The machine ID of the installer goes to /persistence/etc/machine-id, so that the server keeps it: e.g. the" \
  "router gives it the same IP address as the installer."
mkdir -p "$TARGET/persistence/etc"
cp -a "$REPO_DIR" "$TARGET_REPO_DIR"
cp /etc/machine-id "$TARGET/persistence/etc/machine-id"

# ----------------------------------------------------------------------------------------------------------------------
step 7 "Create the secrets"

info "Secrets are not in the repository, which is public: they are files in /persistence/secrets on the server," \
  "readable only by root. nixos/secrets.nix declares them; passwords are saved as hashes, never in clear text."
if [[ $(tty || true) == /dev/tty[0-9]* ]]; then
  if loadkeys "$keymap"; then
    info "Keyboard layout set to \"$keymap\", the one of the server's console, so that the passwords typed now" \
      "work there too."
  else
    warn "Could not set the keyboard layout \"$keymap\": type the passwords as you will at the server's console."
  fi
else
  info "Connected remotely: type the passwords with the keyboard layout you will use to log in."
fi

while IFS=$'\t' read -r -u 3 kind path description; do
  echo
  info "$description ($path):"
  if [[ $kind == password ]]; then
    value=$(read_secret "Password")
  else
    value=$(read_secret "Value")
  fi
  file="$TARGET$path"
  (
    umask 077
    mkdir -p "$(dirname "$file")"
    if [[ $kind == password ]]; then
      printf '%s' "$value" | mkpasswd --stdin >"$file"
    else
      printf '%s' "$value" >"$file"
    fi
  )
done 3< <(jq -r 'to_entries[] | [.value.kind, .value.path, .value.description] | @tsv' <<<"$secrets")
unset value

# ----------------------------------------------------------------------------------------------------------------------
step 8 "Install NixOS"

info "Builds the system and installs it on $TARGET, with the bootloader (this takes a while)."
nixos-install --root "$TARGET" --flake "$TARGET_REPO_DIR/nixos#nixos-server" --no-root-passwd --no-channel-copy

info "Committing the machine-specific files in /etc/nixos of the new system: push them from the server later."
git -C "$TARGET_REPO_DIR" add --all
git -C "$TARGET_REPO_DIR" -c user.name="nixos-server installer" -c user.email="root@nixos-server" \
  commit --quiet -m "chore: add the machine-specific files of the server"

mkdir -p "$TARGET/persistence/var/log"
cp "$LOG" "$TARGET/persistence/var/log/nixos-server-install.log"

info "Unmounting the new system and exporting its ZFS pools, so that it imports them cleanly at the first boot."
umount -R "$TARGET"
zpool export -a

# ----------------------------------------------------------------------------------------------------------------------
step 9 "Reboot"

info "NixOS is installed. Next:" \
  "1. Remove the installer USB drive, then reboot: the machine starts the new system." \
  "2. From another computer, forget the SSH key of the installer, then log in:" \
  "     ssh-keygen -R <ip-address>" \
  "     ssh <user>@<ip-address>" \
  "3. On the server, check the pools and the persistent paths:" \
  "     zpool status" \
  "     findmnt /etc/nixos" \
  "     findmnt /storage" \
  "4. Push the commit in /etc/nixos (machine-specific files) to the repository."
echo
if confirm "Reboot now?"; then
  reboot
fi
