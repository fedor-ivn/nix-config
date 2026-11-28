{ flake, pkgs, ... }:
{
  imports = [
    ./hardware.nix
    flake.inputs.self.nixosModules.common
    flake.inputs.self.nixosModules.server
    flake.inputs.self.nixosModules.sing-box
    flake.inputs.self.nixosModules.syncthing
  ];

  nixos-unified.sshTarget = "fedorivn@fedorivns-homelab";
  managedUsers = [ "fedorivn" ];

  networking.hostName = "fedorivns-homelab";

  services.avahi = {
    enable = true;
    nssmdns4 = true;
    settings.publish = {
      "disable-publishing" = false;
      "publish-addresses" = true;
    };
  };

  # Renames this host's boot entries so the thinkpad's activation does not
  # garbage-collect them off the shared ESP, and forces `default @saved` past
  # the installer's own `default` line. Full reasoning on the matching block in
  # configurations/nixos/fedorivns-thinkpad/default.nix.
  boot.loader.systemd-boot = {
    enable = true;
    extraInstallCommands = ''
      for old in /boot/loader/entries/homelab-nixos-generation-*.conf; do
        [ -f "$old" ] || continue
        num="''${old##*homelab-nixos-generation-}"
        num="''${num%.conf}"
        [ -e "/nix/var/nix/profiles/system-''${num}-link" ] || ${pkgs.coreutils}/bin/rm "$old"
      done
      for f in /boot/loader/entries/nixos-generation-*.conf; do
        [ -f "$f" ] || continue
        if ${pkgs.gnugrep}/bin/grep -q "fedorivns-homelab" "$f"; then
          ${pkgs.gnused}/bin/sed -i 's/^title .*/title Homelab/' "$f"
          ${pkgs.coreutils}/bin/mv "$f" "/boot/loader/entries/homelab-$(${pkgs.coreutils}/bin/basename "$f")"
        fi
      done
      ${pkgs.gnused}/bin/sed -i '/^default /c\default @saved' /boot/loader/loader.conf
    '';
  };
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.timeout = 3;

  # Split-tunnel router: everything that is not RU-inside, private or tailnet
  # leaves through the subscription nodes in secrets.yaml
  # (`sing-box/proxy-outbounds`).
  singBox.enable = true;

  # This host owns the Sync folder in the Syncthing mesh; see
  # modules/nixos/syncthing.nix and lib/syncthing.
  syncthing.enable = true;

  boot.binfmt.emulatedSystems = [ "aarch64-linux" ];
  boot.binfmt.preferStaticEmulators = true;

  users.users.fedorivn.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINPTJX4+FlgbMXuPHsyR90HFYE39dsaEArTV+6PaVxo4 nix-builder@fedorivns-mbp"
  ];

  home-manager.users.fedorivn.me.prompt.hostnameColor = "bold bright-red";

  # nixos-rebuild runs under sudo, which strips SSH_AUTH_SOCK — and with it the
  # agent forwarded from the deploying mac, which is the only way the private
  # nix-secrets input gets fetched here (see the ssh block in
  # configurations/darwin/fedorivns-mbp/default.nix).
  security.sudo.extraConfig = "Defaults env_keep+=SSH_AUTH_SOCK";

  system.stateVersion = "26.05";
}
