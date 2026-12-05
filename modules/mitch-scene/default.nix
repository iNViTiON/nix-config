# The boot splash's scene (mitch whisking, mälu and friends hopping) as a QML component, shared by the login screen
# (../sddm-theme) and the lock screen (../lock-screen): SceneSprite.qml and its shader, which moves every picture on
# the GPU. Anim.js holds the keyframes ported from the boot splash; they are pasted into the shader here.
# Copy everything in the result next to the QML that uses SceneSprite, with the sprites in assets/.
{ pkgs }:
pkgs.runCommand "mitch-scene"
  {
    # qsb compiles the shader for Qt's renderers. Same nixpkgs as Quickshell and SDDM, so the same Qt release:
    # a newer qsb writes files an older Qt can't read.
    nativeBuildInputs = [
      pkgs.qt6.qtshadertools
      pkgs.python3
    ];
    dontWrapQtApps = true;
  }
  ''
    mkdir -p $out
    cp ${./SceneSprite.qml} $out/SceneSprite.qml
    python3 ${./anim-tables.py} ${./Anim.js} ${./sprite.vert} > sprite.vert
    qsb --glsl "100 es,120,150" -o $out/sprite.vert.qsb sprite.vert
    qsb --glsl "100 es,120,150" -o $out/sprite.frag.qsb ${./sprite.frag}
  ''
