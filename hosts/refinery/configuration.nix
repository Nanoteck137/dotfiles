{ config, pkgs, inputs, self, ... }:
let
in {
  imports = [];
  nixpkgs.overlays = [];

  nano.system.type = "plxc";
  nano.system.username = "nanoteck137";
  nano.system.hostname = "refinery";

  nano.system.enableSSH = true;

  environment.systemPackages = with pkgs; [
    vim
  ];

  # system.autoUpgrade.enable = true;

  # Auto delete old generations
  # nix.gc.automatic = true;
  # nix.gc.options = "--delete-older-than 2d";

  nix.settings.sandbox = false;
  nix.settings.trusted-users = [ "refinery" ];

  users.groups.refinery = { };
  users.users.refinery = {
    isSystemUser = true;
    group = "refinery";
    home = "/var/lib/refinery";
  };

  # Passwordless root login on the Proxmox console.
  # SSH still rejects empty passwords by default.
  users.users.root.hashedPassword = "";

  systemd.services.refinery = {
    description = "Refinery build server";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];

    environment = {
      REFINERY_WEB = "${inputs.refinery.packages.x86_64-linux.web}";
      REFINERY_DATA_DIR = "/var/lib/refinery";
    };

    preStart = ''
      if [ ! -f /var/lib/refinery/config.toml ]; then
        ${pkgs.coreutils}/bin/cp ${inputs.refinery}/config.example.toml /var/lib/refinery/config.toml
        ${pkgs.coreutils}/bin/chmod 600 /var/lib/refinery/config.toml
      fi

      if ${pkgs.gnugrep}/bin/grep -q '^jwt_secret = ""' /var/lib/refinery/config.toml; then
        secret=$(${pkgs.coreutils}/bin/head -c 32 /dev/urandom | ${pkgs.coreutils}/bin/base64)
        ${pkgs.gnused}/bin/sed -i "s|^jwt_secret = \"\"|jwt_secret = \"$secret\"|" /var/lib/refinery/config.toml
      fi
    '';

    serviceConfig = {
      ExecStart = "${inputs.refinery.packages.x86_64-linux.backend}/bin/refinery serve --config /var/lib/refinery/config.toml";
      User = "refinery";
      Group = "refinery";
      StateDirectory = "refinery";
      WorkingDirectory = "/var/lib/refinery";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  system.stateVersion = "23.05";
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
}

