# File: /etc/nixos/impermanence.nix
#
# https://nixos.wiki/wiki/Impermanence
# The impermanence module itself is imported in flake.nix.
{ ... }:
{
  # SSH host keys are kept on the persistent dataset, so the server keeps the same identity across reboots.
  services.openssh.hostKeys = [
    {
      type = "ed25519";
      path = "/persistence/etc/ssh/ssh_host_ed25519_key";
    }
    {
      type = "rsa";
      bits = 4096;
      path = "/persistence/etc/ssh/ssh_host_rsa_key";
    }
  ];

  environment.persistence."/persistence" = {
    enable = true;
    hideMounts = true;
    directories = [
      "/etc/nixos"
      "/etc/NetworkManager/system-connections"
      "/var/log"
      "/var/lib/bluetooth"
      "/var/lib/nixos"
      "/var/lib/systemd/coredump"
      "/var/lib/systemd/timers"
      #{ directory = "/var/lib/colord"; user = "colord"; group = "colord"; mode = "u=rwx,g=rx,o="; }
    ];
    files = [
      "/etc/machine-id"
      #{ file = "/etc/nix/id_rsa"; parentDirectory = { mode = "u=rwx,g=,o="; }; }
    ];
  };
}
