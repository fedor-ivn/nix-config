{ ... }:
{
  # No builders here, only the local VM's shape. The homelab build machine lives
  # in configurations/darwin/fedorivns-mbp instead: it is named by its tailnet
  # name, which the corp Mac cannot resolve, so advertising it on every Darwin
  # host only bought a slow SSH timeout on the one host that can never use it.
  # `nix.distributedBuilds` and `builders-use-substitutes` went with it —
  # `nix.linux-builder` sets both itself when enabled, and that is now the only
  # host with anything to distribute to.

  # Local Linux builder VM under launchd. The module turns on
  # `nix.distributedBuilds` and registers itself in `nix.buildMachines`.
  # Enabled per-host (the corp Mac has no use for a 100 GiB build VM).
  nix.linux-builder = {
    # aarch64-linux is native, x86_64-linux comes from binfmt below. Without
    # this list nix only offers the VM aarch64 jobs.
    systems = [ "aarch64-linux" "x86_64-linux" ];
    # Otherwise defaults to `virtualisation.cores`: 8 jobs x 8 cores in 8 GiB.
    maxJobs = 4;

    config = {
      # Upstream defaults are 1 core / 3 GiB / 20 GiB — too small for layered
      # images. `diskSize` is baked when the qcow2 is created; to change it,
      # rm /var/lib/linux-builder/*.qcow2.
      virtualisation.cores = 8;
      virtualisation.darwin-builder = {
        memorySize = 8 * 1024;
        diskSize = 100 * 1024;
        # Self-GC thresholds; the defaults (1 GiB / 3 GiB) are too tight to
        # finish an image build once the store fills.
        min-free = 10 * 1024 * 1024 * 1024;
        max-free = 30 * 1024 * 1024 * 1024;
      };
      # No `preferStaticEmulators` here, unlike the homelab: pkgsStatic.qemu-user
      # for aarch64-musl builds to an empty output (no bin/), yet
      # `staticEmulatorAvailable` still reports true. That picks fixBinary, whose
      # registration points at a /run/binfmt symlink that dangles, so
      # systemd-binfmt exits 0 having registered nothing and every x86_64 build
      # dies with "Exec format error". The dynamic wrapper works and gets
      # /run/binfmt added to the guest's extra-sandbox-paths automatically.
      boot.binfmt.emulatedSystems = [ "x86_64-linux" ];
    };
  };
}
