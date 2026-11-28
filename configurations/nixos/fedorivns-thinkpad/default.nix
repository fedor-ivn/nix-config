# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{ flake, pkgs, ... }:
{
  imports = [
    ./hardware.nix
    flake.inputs.self.nixosModules.default
    flake.inputs.self.nixosModules.syncthing
  ];

  nixos-unified.sshTarget = "fedorivn@fedorivns-thinkpad.local";
  managedUsers = [ "fedorivn" ];

  services.avahi = {
    enable = true;
    nssmdns4 = true;
    settings.publish = {
      "disable-publishing" = false;
      "publish-addresses" = true;
    };
  };

  # Host-specific settings for this machine
  boot.loader.systemd-boot.enable = true;
  # Both NixOS installs on this disk share one ESP (`5E82-1FFB`), which the
  # systemd-boot module does not expect: `systemd-boot-builder.py`'s
  # `garbage_collect()` deletes every `loader/entries/nixos-.+\.conf` that is
  # not a gc_root of *this* rebuild, so either host's activation would otherwise
  # wipe the other's entries. Renaming this host's entries out of that regex is
  # what keeps them, and the first loop is then this host's own GC, since
  # nothing upstream collects a `thinkpad-`-prefixed name.
  #
  # The `sed` is the other half: systemd-boot honors the *first* `default` line
  # and the NixOS installer always writes its own first, so `default @saved`
  # cannot come from `boot.loader.systemd-boot.extraConfig`.
  #
  # The rename is keyed on the hostname appearing inside the entry file. One it
  # misses keeps the upstream name and is then collected by the *other* host —
  # seen once as a surviving orphan `nixos-generation-4.conf`.
  boot.loader.systemd-boot.extraInstallCommands = ''
    for old in /boot/loader/entries/thinkpad-nixos-generation-*.conf; do
      [ -f "$old" ] || continue
      num="''${old##*thinkpad-nixos-generation-}"
      num="''${num%.conf}"
      [ -e "/nix/var/nix/profiles/system-''${num}-link" ] || ${pkgs.coreutils}/bin/rm "$old"
    done
    for f in /boot/loader/entries/nixos-generation-*.conf; do
      [ -f "$f" ] || continue
      if ${pkgs.gnugrep}/bin/grep -q "fedorivns-thinkpad" "$f"; then
        ${pkgs.gnused}/bin/sed -i 's/^title .*/title Thinkpad/' "$f"
        ${pkgs.coreutils}/bin/mv "$f" "/boot/loader/entries/thinkpad-$(${pkgs.coreutils}/bin/basename "$f")"
      fi
    done
    ${pkgs.gnused}/bin/sed -i '/^default /c\default @saved' /boot/loader/loader.conf
  '';
  boot.loader.efi.canTouchEfiVariables = true;

  boot.initrd.luks.devices."luks-12eb18d9-ffeb-4cf7-8afb-1b40347bab6a".device = "/dev/disk/by-uuid/12eb18d9-ffeb-4cf7-8afb-1b40347bab6a";

  networking.hostName = "fedorivns-thinkpad";

  # Sync moved to fedorivns-homelab (same physical machine, dual
  # boot); see modules/nixos/syncthing.nix and lib/syncthing.
  syncthing.enable = false;

  home-manager.users.fedorivn.me.gui.enable = true;
  home-manager.users.fedorivn.me.prompt.hostnameColor = "bold bright-red";
  home-manager.users.fedorivn.home.packages = with pkgs; [ vlc ];

  nix.gc.automatic = true;
  system.stateVersion = "23.11";
}
