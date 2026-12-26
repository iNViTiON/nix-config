# mix-nixos: this was /etc/nixos/configuration.nix. Machine-specific settings stay here;
# everything reusable moved to ../../modules. Help is available in the
# configuration.nix(5) man page and in the NixOS manual (`nixos-help`).
{ inputs, pkgs, ... }:
{
  imports = [
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
    # Secure Boot (lanzaboote), LUKS + TPM2, swap, kernel.
    ./boot.nix
    # Was the `<nixos-hardware/lenovo/thinkpad/x1/13th-gen>` channel import.
    inputs.nixos-hardware.nixosModules.lenovo-thinkpad-x1-13th-gen

    # Split out of the old configuration.nix
    ../../modules/nix.nix
    ../../modules/locale.nix
    ../../modules/networking.nix
    ../../modules/desktop.nix
    ../../modules/fonts.nix
    ../../modules/users.nix
    ../../modules/programs.nix
    ../../modules/services.nix
    ../../modules/packages.nix
    ../../modules/power.nix
    ../../modules/estonian-id.nix
    ../../modules/browser-integration.nix
    ../../modules/browsers.nix # Helium next to Vivaldi (modules/packages.nix), extensions for both
    # niri session (niri-spicy + Dux Shell/DMS) next to Plasma; remove to uninstall.
    ../../modules/compositors.nix

    # Carried over from /etc/nixos unchanged
    ../../modules/boot-animation
    # SDDM login screen with the same scene as the boot splash
    ../../modules/sddm-theme
    # Lock screen with the same scene, run by DMS through `mitch-lock`
    ../../modules/lock-screen
    # Claude Desktop now comes from the claude-desktop-extra flake input
    # (home/hisoft/packages.nix), which replaced claude-desktop.nix. Its NixOS module
    # holds the TPM access rule (tpmAccess below).
    inputs.claude-desktop-extra.nixosModules.default
    ../../modules/docker.nix
    ../../modules/faster-boot.nix
    ../../modules/japanese.nix # fcitx5 + Mozc; Super+Space switches EN/TH/JA
    ../../modules/quick-accents # accented letters in fcitx5's word hints (Ctrl+Alt+H)
    ../../modules/graphics.nix
    # ../../modules/podman.nix
    # Ollama + Gemma 4 + Open WebUI, localhost only, started on demand
    ../../modules/local-llm.nix
    # The NPU translation server's module, from its repo (flake input).
    inputs.local-llm-npu-translator.nixosModules.default
    # AirDrop with iPhones/Macs through Owly (experimental on the BE201), off until `owly radio up`
    ../../modules/airdrop.nix
    ../../modules/quickshare.nix
    ../../modules/rust-replacement.nix
    ../../modules/tunnel.nix
    ../../modules/kanata.nix
    # nixpkgs-xr overlay; also uncomment the `nixpkgs-xr` input in flake.nix
    # ../../modules/vr.nix
    ../../modules/waydroid.nix
  ];

  networking.hostName = "mix-nixos"; # Must match `nixosConfigurations.<name>` in flake.nix.

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General = {
        # Shows battery charge of connected devices on supported
        # Bluetooth adapters. Defaults to 'false'.
        Experimental = true;
        # When enabled other devices can connect faster to us, however
        # the tradeoff is increased power consumption. Defaults to
        # 'false'.
        FastConnectable = true;
      };
    };
  };

  boot.kernelParams = [ "snd_intel_dspcfg.dsp_driver=3" ];
  hardware.keyboard.zsa.enable = true;
  hardware.cpu.intel = {
    npu.enable = true;
    updateMicrocode = true;
  };

  # NPU translation server for Llama Franca and OCR Translate (module and package from the
  # local-llm-npu-translator flake input; `directory` holds the converted model and compile
  # cache): auto-starts at login. All devices are served so clients can pick GPU/CPU, but a
  # plain model name stays on the NPU.
  services.npu-translator = {
    enable = true;
    user = "hisoft";
    directory = "/home/hisoft/Documents/local-llm-npu-translator";
    devices = "all";
  };

  # Claude Desktop keeps its device identity key in the TPM; cloud Cowork and Dispatch
  # only reach this computer's Computer Use with that key. A udev uaccess rule gives
  # whoever is logged in at the screen read/write on /dev/tpmrm0 (never /dev/tpm0).
  # Any program they run can then also clear the TPM, which drops the TPM-sealed keys
  # of both BitLocker (Windows) and the LUKS root (boot.nix): keep the BitLocker
  # recovery key and the LUKS passphrase at hand. Off: set false, switch, log out.
  programs.claude-desktop-extra.tpmAccess.enable = true;

  # mix custom
  services.fprintd.enable = true;

  powerManagement.powerDownCommands = ''
    ${pkgs.systemd}/bin/systemctl stop fprintd.service 2>/dev/null || true
  '';

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Don't build the local NixOS manual (`nixos-help`) on every rebuild; the options are
  # searchable online at search.nixos.org/options.
  documentation.nixos.enable = false;

  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "25.11"; # Did you read the comment?
}
