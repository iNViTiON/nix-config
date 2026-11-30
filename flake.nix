{
  description = "NixOS configuration for mix-nixos (ThinkPad X1 Carbon Gen 13)";

  inputs = {
    # Was the `nixos` channel.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    # Was the `nixos-unstable` channel (`unstable = import <nixos-unstable> { ... }`).
    # Modules get it as the `pkgs-unstable` argument, see `specialArgs` below.
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Was the `nixos-hardware` channel.
    nixos-hardware.url = "github:NixOS/nixos-hardware";

    # `master` until Home Manager branches `release-26.11`; master's release.json already
    # says 26.11, so it matches nixpkgs. Switch to `release-26.11` once that branch exists.
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Was pinned with lon (lon.nix + lon.lock, `frozen: true`) at v1.0.0. Pinned here to the
    # commit of a release tag, so even `nix flake update` can never move it. NixOS 26.11
    # needs v1.1.0 or newer: v1.0.0's module still sets boot.bootspec.enable, which 26.11
    # removed (evaluation fails).
    # To upgrade: `just releases` lists new tags; `just lanzaboote-rev v1.2.0` prints that
    # tag's commit; paste it below, then `just upp lanzaboote`.
    # Boot-critical: read the CHANGELOG first, bump it on its own (not together with other
    # updates), and keep a NixOS USB stick and your LUKS passphrase at hand.
    lanzaboote = {
      url = "github:nix-community/lanzaboote/c1c5edd31802d181c8aa2c71588995d93425d650"; # v1.2.0
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Was `builtins.getFlake "github:AdnanHodzic/auto-cpufreq"` (unlocked master, needed
    # --impure). Runs as a root daemon, so it is pinned to a release tag: `nix flake update`
    # re-resolves the tag to the same commit. To upgrade: `just releases`, change the tag
    # here, then `just upp auto-cpufreq`.
    # No `follows`: it builds with the nixpkgs lock upstream ships and tested with.
    # (`follows` stays on home-manager and lanzaboote, which plug into the system itself
    # and whose docs recommend it.)
    auto-cpufreq.url = "github:AdnanHodzic/auto-cpufreq/v3.2.0";

    # Was `builtins.fetchTarball ".../nixpkgs-xr/archive/main.tar.gz"` in vr.nix.
    # Uncomment together with the ./modules/vr.nix import in hosts/mix-nixos/default.nix.
    # nixpkgs-xr.url = "github:nix-community/nixpkgs-xr";

    # ---- Formerly installed imperatively with `nix profile add` ----

    # Taken straight from its GitHub flake (no `follows`), like the old `nix profile`
    # install. Upstream commits no flake.lock, so its nixpkgs (nixos-unstable) is whatever
    # was current when this input was last locked/updated, recorded in our flake.lock.
    claude-desktop-extra.url = "github:patrickjaja/claude-desktop-extra";

    # nono: kernel-enforced sandbox for AI agents (home/hisoft/packages.nix). Only the
    # `prebuilt` output is used (official release binary; upstream CI refreshes its hashes
    # on each release), so no compile. `follows` is safe: just fetchurl + autoPatchelf.
    nono = {
      url = "github:nolabs-ai/nono";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Own project (local clone: ~/Documents/MangaMeeyaCE), uses its own flake.lock (no
    # `follows`), so the system gets the same build as `nix build` in the repo.
    # Tracks the pushed `main` branch. After pushing: `nix flake update mangameeya-rush`.
    # To try unpushed local work without touching flake.lock:
    #   nixos-rebuild build --override-input mangameeya-rush git+file:///home/hisoft/Documents/MangaMeeyaCE
    mangameeya-rush.url = "github:iNViTiON/MangaMeeyaRush";

    # Own fork of Strata (keyboard-first file manager, local clone: ~/Documents/strata):
    # upstream plus my features, assembled on the `release` branch by the fork's CI, which
    # also uploads the build to the invition Cachix cache (./modules/nix.nix). No `follows`:
    # the package must be built from the fork's own flake.lock, or it won't match the
    # cached build and gets compiled here instead. Update: `just upp strata`.
    strata.url = "github:iNViTiON/strata/release";

    # Ladybird browser, official alpha releases (modules/browsers.nix). Its bot checks for a
    # release every 12 h and only merges to `main` after CI has built it and uploaded it to
    # the sayidabyan Cachix cache (./modules/nix.nix). Download only, never compiled here
    # (hours): no `follows` and no overlay, or the build stops matching the cached one, and
    # `just switch` refuses to rebuild if the locked version isn't in the cache
    # (Justfile, _ladybird-cached). Update: `just upp ladybird`.
    ladybird.url = "github:sayidabyan/ladybird-flake";

    # Th1nkK1D's NixOS config, for its Codiff (Git diff viewer) package, not in nixpkgs yet;
    # used by modules/nix.nix. Only the package file is taken (`flake = false`), built with
    # our nixpkgs-unstable. Update: `just upp th1nkk1d`.
    th1nkk1d = {
      url = "github:Th1nkK1D/nixos-config";
      flake = false;
    };

    # Own project (local clone: ~/Documents/xdg-desktop-portal-layercapture): the
    # InputCapture portal backend for niri that makes KDE Connect's "Share input devices"
    # work. Used by modules/compositors.nix through its NixOS module; the package is built
    # with this config's nixpkgs, so `follows` only avoids fetching the flake's own pin.
    # Tracks the pushed `main` branch. After pushing: `nix flake update layercapture`.
    # To try unpushed local work without touching flake.lock:
    #   nixos-rebuild build --override-input layercapture git+file:///home/hisoft/Documents/xdg-desktop-portal-layercapture
    layercapture = {
      url = "github:iNViTiON/xdg-desktop-portal-layercapture";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # niri fork with experimental HDR output (mainline niri has none yet), used by
    # modules/compositors.nix. Community fork by kode54 tracking the `spicy-main` branch;
    # built from source (no binary cache), with its own nixpkgs lock.
    niri-spicy.url = "github:losnoco/niri/spicy-main";
    # niri-spicy's Cargo.toml patches Smithay to a sibling checkout (../smithay) of this
    # fork, which holds the HDR / color-management code; modules/compositors.nix puts it
    # there at build time. Update both together: `just upp niri-spicy niri-spicy-smithay`.
    niri-spicy-smithay = {
      url = "github:losnoco/smithay/spicy-master";
      flake = false;
    };
    # numtide's llm-agents.nix: fresh builds of AI-agent tools (agent-browser, home/hisoft/
    # packages.nix), as in lk-nix. No `follows`: its binary cache (modules/nix.nix) only
    # has builds made with its own nixpkgs.
    llm-agents.url = "github:numtide/llm-agents.nix";

    # gputaskman: GPU task manager TUI (per-process VRAM, Intel/AMD/NVIDIA), alias `gtop`
    # (home/hisoft/bash.nix). Follows nixpkgs-unstable, which it is developed against.
    gputaskman = {
      url = "github:shanselman/gputaskman";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    # Helium, a Chromium-based privacy browser (imputnet/helium), packaged from upstream's
    # .deb with a NixOS module (modules/browsers.nix). Follows the default branch;
    # `just upp helium` updates it.
    helium = {
      url = "github:oxcl/nix-flake-helium-browser";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Dux Shell (DMS) plugins, was AvengeMedia/dms-plugins (modules/compositors.nix uses
    # DankKDEConnect, "Phone Connect"). Follows the repo's default branch; `just upp dms-plugins` updates it. Its
    # plugins need a matching DMS (DMS itself comes from nixpkgs).
    dms-plugins = {
      url = "github:duxlabs-dev/dux-plugins";
      flake = false;
    };

    # Third-party DMS plugins by hthienloc (modules/compositors.nix uses quickCapture and
    # screenkey). They run shell commands inside DMS, so read what a
    # `just upp dms-plugins-hthienloc` pulls in.
    dms-plugins-hthienloc = {
      url = "github:hthienloc/dms-plugins";
      flake = false;
    };

    # Own projects, both on the main branch; `just upp <name>` after pushing changes.
    # OCR Translate: DMS plugin, OCR (Tesseract) plus translation through the NPU translator
    # (modules/compositors.nix). A fork of hthienloc's ocrScanner.
    dms-ocr-translate = {
      url = "github:iNViTiON/dms-ocr-translate";
      flake = false;
    };
    # NPU translation server: only its NixOS module comes from here (hosts/mix-nixos); the
    # service runs from the checkout in ~/Documents, which holds the converted model.
    local-llm-npu-translator = {
      url = "github:iNViTiON/local-llm-npu-translator";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Llama Franca browser extension, my fork's `npu` branch (local clone:
    # ~/Documents/llama-franca). Source only (`flake = false`); built by
    # pkgs/llama-franca/package.nix, wired up in modules/nix.nix. After pushing:
    # `just upp llama-franca`; if pnpm-lock.yaml changed, also refresh its pnpmDeps hash.
    llama-franca = {
      url = "github:iNViTiON/llama-franca/npu";
      flake = false;
    };

    # AirDrop on a non-Apple Wi-Fi card (./modules/airdrop.nix): Owly runs AWDL in userspace
    # and brings a NixOS module (owlyd, the radio service, and the `owly` CLI). Was
    # omdrop-owl. owlyd runs as root, so read its changes before `just upp owly`. Follows
    # the default branch.
    owly = {
      url = "github:t4t5/owly";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-unstable,
      home-manager,
      ...
    }@inputs:
    let
      system = "x86_64-linux";

      # The only extra nixpkgs instance: created once here, never inside modules, and
      # shared by the NixOS and Home Manager modules.
      pkgs-unstable = import nixpkgs-unstable {
        inherit system;
        config.allowUnfree = true;
      };

      # `specialArgs` rather than `_module.args`, so `inputs` can be used in `imports`.
      specialArgs = { inherit inputs pkgs-unstable; };
    in
    {
      nixosConfigurations.mix-nixos = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules = [
          ./hosts/mix-nixos

          home-manager.nixosModules.home-manager
          {
            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              # The first activation moves the existing ~/.bashrc, ~/.bash_profile and
              # ~/.profile to *.hm-backup instead of failing on them.
              backupFileExtension = "hm-backup";
              # NixOS `specialArgs` do not reach Home Manager modules on their own.
              extraSpecialArgs = specialArgs;
              users.hisoft = import ./home/hisoft;
            };
          }
        ];
      };

      # Local package additions/overrides, applied to the system pkgs in modules/nix.nix.
      overlays.default = import ./overlays;

      # Build the local packages on their own, e.g. `nix build .#usbeehive`.
      # Taken from the system's pkgs, so they are exactly what gets installed.
      packages.${system} = {
        inherit (self.nixosConfigurations.mix-nixos.pkgs) usbeehive;
      };

      # `nix fmt`
      formatter.${system} = nixpkgs.legacyPackages.${system}.nixfmt-tree;
    };
}
