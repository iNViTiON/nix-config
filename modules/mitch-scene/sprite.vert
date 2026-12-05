#version 440
// Moves one picture of the login and lock screens' scene (SceneSprite.qml). QML passes one time value per frame; the
// movement itself is worked out here for the picture's four corners, on the GPU, the same way as the boot splash
// (../boot-animation/mitch-theme/mitch.script). Anim.js's keyframe tables are pasted in at build time, in place of
// the ANIM_TABLES marker line below (anim-tables.py, ./default.nix).

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;

layout(location = 0) out vec2 coord;
layout(location = 1) out float alpha;
layout(location = 2) out float frame;

// Same block in sprite.frag. Names match SceneSprite.qml's properties.
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;      // seconds, already wrapped to one cycle of this picture's movement
    float kind;      // 0 hopping or jiggling friend, 1 decoration, 2 mitch, 3 mitch's swish
    float period;    // seconds per hop, per wave or per bob
    float delay;     // friend: start offset (Anim "dl"); decoration: phase (0..1)
    float hopHeight; // friend: jump height
    float squash;    // friend: squash and stretch amount
    float travel;    // friend: sideways travel over two hops; 0 stays in place
    float jig;       // friend: 1 jiggles in place instead of hopping
    float originX;   // friend: middle of the drawing when it faces left (its natural way)
    float originY;   // friend: its feet
    float flipShift; // friend: how much further right the middle is in the mirrored picture
    float twinkle;   // decoration: 1 fades in and out
    float floats;    // decoration: 1 drifts up and down
};

// ANIM_TABLES

// easing into the next keyframe: 1 out (fast then slow), 2 in (slow then fast), otherwise smooth
float ease(float u, float k) {
    if (k > 0.5 && k < 1.5)
        return 1.0 - (1.0 - u) * (1.0 - u);
    if (k > 1.5)
        return u * u;
    return u * u * (3.0 - 2.0 * u);
}

// height (x) and squash (y) of a hop at phase u
vec2 hopAt(float u) {
    vec4 a = HOP[0];
    vec4 b = HOP[1];
    for (int i = 1; i < HOP_N - 1; i++) {
        if (u >= HOP[i].x) {
            a = HOP[i];
            b = HOP[i + 1];
        }
    }
    float f = ease((u - a.x) / (b.x - a.x), a.w);
    return vec2(mix(a.y, b.y, f), mix(a.z, b.z, f));
}

// jiggle and sideways travel: smooth steps through (phase, value) pairs
float jigAt(float u) {
    vec2 a = JIG[0];
    vec2 b = JIG[1];
    for (int i = 1; i < JIG_N - 1; i++) {
        if (u >= JIG[i].x) {
            a = JIG[i];
            b = JIG[i + 1];
        }
    }
    return mix(a.y, b.y, ease((u - a.x) / (b.x - a.x), 0.0));
}

float xAt(float u) {
    vec2 a = XS[0];
    vec2 b = XS[1];
    for (int i = 1; i < XS_N - 1; i++) {
        if (u >= XS[i].x) {
            a = XS[i];
            b = XS[i + 1];
        }
    }
    return mix(a.y, b.y, ease((u - a.x) / (b.x - a.x), 0.0));
}

void main() {
    const float TAU = 6.28318530718;
    vec2 pos = qt_Vertex.xy;
    float a = 1.0;
    float f = 0.0;

    if (kind < 0.5) {
        // a friend hopping, or jiggling in place
        float u = fract((time - delay) / period);
        float u2 = fract((time - delay) / (2.0 * period));
        float sy;
        float lift;
        if (jig > 0.5) {
            sy = 1.0 + jigAt(u) * 0.035;
            lift = 0.0;
        } else {
            vec2 hop = hopAt(u);
            sy = 1.0 + hop.y * squash;
            lift = hop.x * hopHeight;
        }
        float sx = 1.0 - 0.65 * (sy - 1.0);
        // natural drawings face left; the first half of each two-hop cycle faces the travel direction
        bool right = travel != 0.0 && (u2 < 0.5 ? travel > 0.0 : travel < 0.0);
        float shift = right ? flipShift : 0.0;
        vec2 origin = vec2(originX + shift, originY);
        pos = vec2(xAt(u2) * travel - shift, -lift) + origin + (pos - origin) * vec2(sx, sy);
        f = right ? 1.0 : 0.0;
    } else if (kind < 1.5) {
        // stars, arcs and dashes
        float wave = sin(TAU * (time / period + delay));
        pos.y += floats * 14.0 * wave;
        a = twinkle > 0.5 ? 0.25 + 0.75 * (0.5 + 0.5 * wave) : 1.0;
    } else {
        // mitch bobs while crafting; the swish goes through its three pictures once per bob
        pos.y -= 5.0 * (0.5 - 0.5 * cos(TAU * time / period));
        if (kind > 2.5) {
            float sp = fract(time / period);
            f = mod(floor(sp * 3.0), 3.0);
            a = sin(0.5 * TAU * sp);
        }
    }

    coord = qt_MultiTexCoord0;
    alpha = a;
    frame = f;
    gl_Position = qt_Matrix * vec4(pos, 0.0, 1.0);
}
