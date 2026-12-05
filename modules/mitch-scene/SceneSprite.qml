import QtQuick

// One picture of the login and lock screens' scene: a friend, a decoration, mitch or the swish. Its shader
// (sprite.vert and sprite.frag, compiled in at build time, ./default.nix) works out the movement on the GPU, the same
// way the boot splash moves it; QML only hands it one time value per frame.
ShaderEffect {
    id: sprite

    // scene time from the lock, and how long this picture's movement takes to repeat exactly. Only the time within
    // one cycle goes to the shader: the GPU's 32-bit floats would lose precision on a long-running scene time.
    property real sceneTime: 0
    property real cycle: 1
    readonly property real time: sceneTime % cycle

    // see sprite.vert for what each one means
    property real kind: 0
    property real period: 1
    property real delay: 0
    property real hopHeight: 0
    property real squash: 0
    property real travel: 0
    property real jig: 0
    property real originX: 0
    property real originY: 0
    property real flipShift: 0
    property real twinkle: 0
    property real floats: 0

    // natural drawing, and the mirrored one or the swish's other two pictures when there are any
    property url source0
    property url source1
    property url source2
    property bool mipmap: true
    readonly property size sourceSize: img0.sourceSize

    property var tex0: img0
    property var tex1: sprite.source1.toString() !== "" ? img1 : img0
    property var tex2: sprite.source2.toString() !== "" ? img2 : img0

    vertexShader: "sprite.vert.qsb"
    fragmentShader: "sprite.frag.qsb"

    Image { id: img0; source: sprite.source0; smooth: true; mipmap: sprite.mipmap; visible: false }
    Image { id: img1; source: sprite.source1; smooth: true; mipmap: sprite.mipmap; visible: false }
    Image { id: img2; source: sprite.source2; smooth: true; mipmap: sprite.mipmap; visible: false }
}
