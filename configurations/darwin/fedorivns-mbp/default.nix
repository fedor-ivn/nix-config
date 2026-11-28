{ flake, pkgs, ... }:
let
  secrets = flake.inputs.secrets.values;
in
{
  imports = [ flake.inputs.self.darwinModules.default ];

  nixpkgs.hostPlatform = "aarch64-darwin";
  nixpkgs.config.allowUnfree = true;
  system.stateVersion = 5;

  # TODO: make it DRY with substitutions
  system.primaryUser = "fedorivn";
  managedUsers = [ "fedorivn" ];

  networking.hostName = "fedorivns-mbp";
  networking.localHostName = "fedorivns-mbp";
  networking.computerName = "fedorivns-mbp";
  networking.knownNetworkServices = [
    "USB Controls 2"
    "USB Controls"
    "USB 10/100/1000 LAN"
    "Thunderbolt Bridge"
    "Wi-Fi"
  ] ++ secrets.knownNetworkServices;

  networking.dns = [
    "8.8.8.8"
    "8.8.4.4"
    "1.1.1.1"
    "1.0.0.1"
    "2001:4860:4860::8888"
    "2001:4860:4860::8844"
  ];

  nix.linux-builder.enable = true;

  home-manager.users.fedorivn.home.packages = with pkgs; [
    iina
    zoom-us
    slack
    qbittorrent
    hoppscotch
  ];

  home-manager.users.fedorivn.me.gui.enable = true;
  home-manager.users.fedorivn.me.prompt.hostnameColor = "bold bright-purple";

  home-manager.users.fedorivn.programs = {
    codex.enable = true;
    tunnelAgent.enable = true;
    secretTool1.enable = true;
    secretTool2.enable = true;
    secretTool3.enable = true;
    glab.config.enable = false;
    telegramMcp.enable = false;
    secretDockerHelper.enable = true;
    # sing-box configs for SFM (the GUI app); this host's WireGuard identity
    # comes from secrets.yaml. The homelab runs sing-box as a system service
    # instead.
    singBox.enable = true;
    # This is the replica that generates recurring tasks.
    taskwarrior.generateRecurring = true;
    sshAliases.enable = true;
    syncthing.enable = true;
  };

  # `just a homelab` builds on the homelab itself, and that build fetches the
  # private nix-secrets input over SSH. The homelab holds no GitHub key by
  # design, so it borrows this agent — declared here rather than passed as a
  # flag so every deploy gets it.
  home-manager.users.fedorivn.programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings."fedorivns-homelab.local" = {
      ForwardAgent = true;
    };
  };

  homebrew.casks = [
    "obs"
    "sfm"
  ];
}
