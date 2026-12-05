# Lock screen: DMS hands every lock to `mitch-lock` (customPowerActionLock, set in home/hisoft/lock.nix). It is
# a Quickshell session lock showing the desktop wallpaper behind the same scene as the boot splash and login
# screen, with a clock, password and fingerprint unlock, media controls and a count of new notifications.
# The sprites come from the boot splash, and the scene (SceneSprite and its shader) is shared with the login screen
# (../mitch-scene); both are copied in at build time.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  sprites = [
    "mitch" "malu" "pear_n" "pear_f" "bean_n" "bean_f" "round_n" "round_f" "bean2_n" "bean2_f" "flat_n"
    "a_star" "a_yarc" "a_arc" "a_bdash" "a_pdash" "swish0" "swish1" "swish2"
  ];

  # Gaegu with ä ö ü õ and kana added (../mitch-font)
  font = import ../mitch-font { inherit pkgs; };

  # SceneSprite.qml and its compiled shader, shared with the login screen
  scene = import ../mitch-scene { inherit pkgs; };

  qml = pkgs.stdenvNoCC.mkDerivation {
    pname = "mitch-lock-qml";
    version = "1";
    src = ./qml;
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      mkdir -p $out/assets
      cp *.qml $out/
      cp ${scene}/* $out/
      ${lib.concatMapStringsSep "\n" (n: "cp ${../boot-animation/mitch-theme}/${n}.png $out/assets/") sprites}
      cp ${font}/share/fonts/truetype/Gaegumitch-Regular.ttf $out/assets/Gaegumitch.ttf
      runHook postInstall
    '';
  };

  quickshell = config.programs.dux-shell.quickshell.package;

  # Small helper the lock screen runs for the profile picture, the wallpaper's brightness and the weather location.
  # (The status line reads NetworkManager, BlueZ, PipeWire and UPower directly, in shell.qml.)
  mitch-lock-info = pkgs.writeShellApplication {
    name = "mitch-lock-info";
    runtimeInputs = with pkgs; [
      coreutils
      gnugrep
      imagemagick
      socat
    ];
    text = ''
      case "''${1:-}" in
        luma)
          # average brightness of a wallpaper, 0 (black) to 1 (white), so the lock only dims bright pictures
          magick "$2" -resize '1x1!' -colorspace Gray -format '%[fx:mean]' info:
          ;;
        profile)
          for f in "/var/lib/AccountsService/icons/$(id -un)" "$HOME/.face" "$HOME/.face.icon"; do
            if [ -f "$f" ]; then
              echo "$f"
              break
            fi
          done
          ;;
        location)
          # DMS keeps the detected location; ask it over its socket, like DMS's own weather does
          sock="''${DMS_SOCKET:-}"
          if [ -z "$sock" ]; then
            for f in "/run/user/$(id -u)"/danklinux-*.sock; do
              if [ -S "$f" ]; then
                sock="$f"
                break
              fi
            done
          fi
          if [ -n "$sock" ]; then
            { printf '{"id":1,"method":"location.getState"}\n'; sleep 2; } \
              | timeout 6 socat - "UNIX-CONNECT:$sock" 2>/dev/null | grep '"id":1' | head -n 1 || true
          fi
          ;;
        *)
          echo "usage: mitch-lock-info profile|location|luma PATH" >&2
          exit 2
          ;;
      esac
    '';
  };

  # Stable command name for DMS's settings; the QML store path inside changes with every edit. If Quickshell
  # fails for any reason (QML error, crash), fall back to swaylock so the screen never stays unlocked.
  # The lock runs on the low-power E-cores only (the CPUs the kernel lists for cpu_atom; on this Lunar Lake 4-7),
  # so its frame work never wakes a P-core; the GPU drawing is unaffected. Only this process and its children:
  # the rest of the session keeps every core. Without hybrid cores (no cpu_atom) it runs unpinned.
  mitch-lock = pkgs.writeShellApplication {
    name = "mitch-lock";
    runtimeInputs = [
      quickshell
      mitch-lock-info
      pkgs.swaylock
      pkgs.util-linux
      pkgs.coreutils
    ];
    text = ''
      exec 9>"''${XDG_RUNTIME_DIR:-/tmp}/mitch-lock.lock"
      flock -n 9 || exit 0
      log="''${XDG_STATE_HOME:-$HOME/.local/state}/mitch-lock.log"
      mkdir -p "$(dirname "$log")"
      pin=()
      ecores=$(cat /sys/devices/cpu_atom/cpus 2>/dev/null || true)
      # tried first, so a list taskset can't apply runs the lock unpinned rather than failing over to swaylock
      if [ -n "$ecores" ] && taskset -c "$ecores" true 2>/dev/null; then
        pin=(taskset -c "$ecores")
      fi
      if "''${pin[@]}" quickshell -p ${qml} >>"$log" 2>&1; then
        exit 0
      fi
      echo "$(date -Is) mitch-lock: quickshell failed, falling back to swaylock" >>"$log"
      exec swaylock -c 000000
    '';
  };
in
{
  environment.systemPackages = [
    mitch-lock
    mitch-lock-info
  ];

  # Password-only stack, and a fingerprint-only stack: run side by side so a fingerprint wait never blocks the
  # password prompt (pam_fprintd inside the password stack would).
  security.pam.services.mitch-lock.fprintAuth = false;
  security.pam.services.mitch-lock-fprint = {
    unixAuth = false;
    fprintAuth = true;
  };
}
