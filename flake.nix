{
  description = "Dawn: a NixOS for everyone";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      lib = nixpkgs.lib;
      pkgs = nixpkgs.legacyPackages.${system};

      # Where installed machines fetch updates from (the `release` branch only moves to tested tags).
      dawnFlakeUrl = "github:shh-k/dawn/release";

      # Used by installed machines' /etc/nixos/flake.nix and by our own configs.
      # The hardware report (nixos-facter) sits beside hardware-configuration.nix in /etc/nixos.
      # Found here, not in the installed flake.nix, so machines installed before v2 pick it up
      # through the normal update without anyone editing their flake.
      facterReport = modules:
        let
          candidates = map (m: dirOf m + "/facter.json") (builtins.filter builtins.isPath modules);
        in
        lib.findFirst builtins.pathExists null candidates;

      mkSystem = { modules ? [ ] }:
        let report = facterReport modules; in
        lib.nixosSystem {
          inherit system;
          specialArgs = { inherit dawnFlakeUrl; dawn = self; };
          modules = [ self.nixosModules.default ] ++ modules
            ++ lib.optional (report != null) { hardware.facter.reportPath = report; };
        };
    in
    {
      lib = { inherit mkSystem dawnFlakeUrl; };

      nixosModules.default = ./modules;
      # Also part of default (off unless dawn.family.enable); exported for the Task 1 interface.
      nixosModules.family = ./modules/family.nix;

      packages.${system} = {
        dawn-welcome = pkgs.callPackage ./pkgs/dawn-welcome { };
        nixos-facter = pkgs.callPackage ./pkgs/nixos-facter { };
        iso = self.nixosConfigurations.iso.config.system.build.isoImage;
      };

      nixosConfigurations.vm = mkSystem { modules = [ ./hosts/vm.nix ]; };

      # CI-only: a Turing+ NVIDIA machine, so the binary cache holds the open driver for the current kernel.
      nixosConfigurations.ci-nvidia-turing = mkSystem { modules = [ ./hosts/vm.nix ./hosts/ci-nvidia-turing.nix ]; };

      nixosConfigurations.iso = lib.nixosSystem {
        inherit system;
        specialArgs = { inherit nixpkgs dawnFlakeUrl; dawn = self; };
        modules = [ ./installer/iso.nix ];
      };

      checks.${system} = {
        eval = import ./tests/eval.nix { inherit self pkgs lib; };
        hardware = import ./tests/hardware.nix { inherit self pkgs lib; };
        appstore = import ./tests/appstore.nix { inherit pkgs; };
        hardware-detect = import ./tests/hardware-detect.nix { inherit self pkgs; };
        base = import ./tests/base.nix { inherit self pkgs; };
        compat = import ./tests/compat.nix { inherit self pkgs; };
        updates = import ./tests/updates.nix { inherit self pkgs; };
        undo = import ./tests/undo.nix { inherit self pkgs; };
        looks = import ./tests/looks.nix { inherit self pkgs; };
        welcome = import ./tests/welcome.nix { inherit self pkgs; };
        iso-boot = import ./tests/iso-boot.nix { inherit self pkgs nixpkgs; };
      };
    };
}
