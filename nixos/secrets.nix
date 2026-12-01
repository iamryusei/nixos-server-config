# File: /etc/nixos/secrets.nix
#
# Secrets are files that exist only on the server, in /persistence/secrets, and never in this repository (which is
# public). The configuration only references their paths, so their content never enters the Nix store (which is
# readable by every user).
#
# The installer (scripts/install.sh) asks for every secret declared in "secrets" below and creates its file.
# To add a secret: declare it below, then use its path in an option that reads a file (usually named "...File", e.g.
# "passwordFile" or "environmentFile"). On an installed server, create its file by hand before "nixos-rebuild".
{ config, lib, ... }:
let
  secretsDir = "/persistence/secrets";
  cfg = config.secrets;
in
{
  options.secrets = lib.mkOption {
    description = "Secret files used by the configuration, created by the installer.";
    default = { };
    type = lib.types.attrsOf (
      lib.types.submodule (
        { name, ... }:
        {
          options = {
            description = lib.mkOption {
              type = lib.types.str;
              description = "What the secret is, shown by the installer when it asks for it.";
            };
            kind = lib.mkOption {
              type = lib.types.enum [
                "password"
                "text"
              ];
              description = ''
                "password": the installer asks for a password and saves its hash (for "hashedPasswordFile").
                "text": the installer saves exactly what is typed.
              '';
            };
            path = lib.mkOption {
              type = lib.types.str;
              default = "${secretsDir}/${name}";
              readOnly = true;
              description = "Path of the file on the server.";
            };
          };
        }
      )
    );
  };

  config = {
    secrets = {
      root-password = {
        description = "Password of the root user";
        kind = "password";
      };
      leonard0-password = {
        description = "Password of the leonard0 user";
        kind = "password";
      };
    };

    users.users.root.hashedPasswordFile = cfg.root-password.path;
    users.users.leonard0.hashedPasswordFile = cfg.leonard0-password.path;

    # Only root can read the secrets; the directory is created if missing.
    systemd.tmpfiles.rules = [ "d ${secretsDir} 0700 root root -" ];

    # "nixos-install" and "nixos-rebuild switch/boot/test" fail before changing anything if a secret file is missing
    # or empty.
    system.preSwitchChecks.secrets = ''
      missing=0
      for file in ${lib.escapeShellArgs (lib.mapAttrsToList (_: secret: secret.path) cfg)}; do
        if [ ! -s "$file" ]; then
          echo "Secret file missing or empty: $file (see nixos/secrets.nix)" >&2
          missing=1
        fi
      done
      exit "$missing"
    '';
  };
}
