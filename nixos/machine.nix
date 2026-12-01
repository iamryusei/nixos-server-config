# File: /etc/nixos/machine.nix
#
# Values specific to the machine this configuration is installed on. The installer (scripts/install.sh) overwrites
# this file with the values of the machine; until then, the configuration does not build.
{
  # Random 8-character hex ID that ZFS uses to recognize the pools of this machine.
  networking.hostId = null;
}
