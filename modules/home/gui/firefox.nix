{ config, lib, ... }:
lib.mkIf config.me.gui.enable {
  home.file.".mozilla/firefox/profiles.ini".force = true;

  programs.firefox = {
    enable = true;
    # nixpkgs' Firefox wrapper exports MOZ_APP_DATA=$HOME/.mozilla/firefox, so
    # it never reads the macOS-default "Application Support/Firefox" that HM
    # would pick otherwise — profiles.ini written there is dead weight.
    configPath = ".mozilla/firefox";
    profiles.default = {
      id = 0;
      name = "default";
      path = "default";
      isDefault = true;
    };
  };
}
