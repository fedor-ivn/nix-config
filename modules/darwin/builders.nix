{ config, ... }:
{
  # `nix.linux-builder` sets both of these itself, but only when it is enabled,
  # and the corp Mac gets the homelab without the VM.
  nix.distributedBuilds = true;
  nix.settings.builders-use-substitutes = true;

  # The homelab outranks the local VM for both arches: `speedFactor` is per
  # machine, not per system, so 4 beats the linux-builder's default 1
  # everywhere. That is deliberate.
  #
  # x86_64-linux must land here because it is native: under the VM's qemu-user
  # it builds, but rustc dies with "uncaught target signal 11 (Segmentation
  # fault)", so anything Rust-shaped is unbuildable emulated.
  #
  # aarch64-linux is emulated on the homelab and slower than the VM, but in
  # practice the only aarch64 thing built here is the builder VM's own image,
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
