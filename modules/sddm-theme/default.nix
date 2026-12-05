# SDDM login screen with the same scene as the boot splash (./../boot-animation/mitch-theme): mitch whisking,
# mälu hopping, friends around, on true black. The sprites are the splash's own PNGs, and the scene (SceneSprite
# and its shader) is shared with the lock screen (../mitch-scene); both are copied in at build time.
{ config, pkgs, ... }:
let
  # The theme directory is named after a hash of its files and the scene's. Store files all share one timestamp,
  # so Qt's compiled-QML cache (keyed by path) would keep serving the previous version of an updated theme.
  # A new name for every change gives it a new path, so the cache never matches stale code.
  qmlFiles = [ "Main.qml" "metadata.desktop" "theme.conf" ];
  sceneFiles = [ "SceneSprite.qml" "sprite.vert" "sprite.frag" "Anim.js" "anim-tables.py" ];
  hash = builtins.substring 0 8 (
    builtins.hashString "sha256" (
      pkgs.lib.concatMapStrings (f: builtins.readFile (./theme + "/${f}")) qmlFiles
      + pkgs.lib.concatMapStrings (f: builtins.readFile (../mitch-scene + "/${f}")) sceneFiles
    )
  );
  themeName = "mitch-${hash}";
  sprites = [
    "mitch" "malu" "pear_n" "pear_f" "bean_n" "bean_f" "round_n" "round_f" "bean2_n" "bean2_f" "flat_n"
    "a_star" "a_yarc" "a_arc" "a_bdash" "a_pdash" "swish0" "swish1" "swish2"
  ];
  # Gaegu with ä ö ü õ and kana added (../mitch-font), also used by the lock screen
  font = import ../mitch-font { inherit pkgs; };
  # SceneSprite.qml and its compiled shader, shared with the lock screen
  scene = import ../mitch-scene { inherit pkgs; };
  mitch-sddm-theme = pkgs.stdenvNoCC.mkDerivation {
    pname = "sddm-theme-mitch";
    version = "1";
    src = ./theme;
    dontBuild = true;
    installPhase = ''
      runHook preInstall
      dir=$out/share/sddm/themes/${themeName}
      mkdir -p $dir/assets
      cp *.qml metadata.desktop theme.conf $dir/
      cp ${scene}/* $dir/
      ${pkgs.lib.concatMapStringsSep "\n" (n: "cp ${../boot-animation/mitch-theme}/${n}.png $dir/assets/") sprites}
      cp ${font}/share/fonts/truetype/Gaegumitch-Regular.ttf $dir/assets/Gaegumitch.ttf
      runHook postInstall
    '';
  };
in
{
  services.displayManager.sddm.theme = themeName;
  environment.systemPackages = [ mitch-sddm-theme ];

  # The login screen runs on the low-power E-cores only, like the lock screen (../lock-screen): its frame work
  # never wakes a P-core, and the GPU drawing is unaffected. The greeter (its compositor and sddm-greeter) runs in
  # the sddm user's own login session, so limiting that user's slice covers it and nothing else; the desktop
  # session after login runs as its own user, on every core. 4-7 are this Lunar Lake's E-cores
  # (/sys/devices/cpu_atom/cpus).
  systemd.slices."user-${toString config.ids.uids.sddm}" = {
    overrideStrategy = "asDropin";
    sliceConfig.AllowedCPUs = "4-7";
  };
}
