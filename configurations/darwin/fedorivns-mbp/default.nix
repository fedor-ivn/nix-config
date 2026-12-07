{ flake, config, pkgs, ... }:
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

  # Only this host has a Linux builder, so the homelab is registered here rather
  # than in modules/darwin/builders.nix — `fedorivns-homelab` is a tailnet name
  # and the corp Mac cannot resolve it.
  #
  # The homelab outranks the local VM for both arches: `speedFactor` is per
  # machine, not per system, so 4 beats the linux-builder's default 1
  # everywhere. That is deliberate.
  #
  # x86_64-linux must land there because it is native: under the VM's qemu-user
  # it builds, but rustc dies with "uncaught target signal 11 (Segmentation
  # fault)", so anything Rust-shaped is unbuildable emulated.
  #
  # aarch64-linux is emulated on the homelab and slower than the VM, but in
  # practice the only aarch64 thing built there is the builder VM's own image,
  # whose closure is almost entirely substituted. Keeping it listed is what
  # stops a VM that is down or still booting from deadlocking its own rebuild.
  nix.buildMachines = [
    {
      hostName = "fedorivns-homelab";
      sshUser = "fedorivn";
      protocol = "ssh-ng";
      sshKey = "${config.system.primaryUserHome}/.ssh/nix-builder";
      systems = [ "x86_64-linux" "aarch64-linux" ];
      maxJobs = 6;
      speedFactor = 4;
      supportedFeatures = [ "benchmark" "big-parallel" "kvm" "nixos-test" ];
      publicHostKey = "c3NoLWVkMjU1MTkgQUFBQUMzTnphQzFsWkRJMU5URTVBQUFBSU9RSmhoM0RhVGRzMTRmSUNxVXY5RDZNY0JEZ0s5MzJsbTAwUzFiY0U2ZXg=";
    }
  ];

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
