#version 440
// Draws one picture of the login and lock screens' scene; sprite.vert moves it and picks which picture shows.

layout(location = 0) in vec2 coord;
layout(location = 1) in float alpha;
layout(location = 2) in float frame;

layout(location = 0) out vec4 fragColor;

// Same block as in sprite.vert
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float kind;
    float period;
    float delay;
    float hopHeight;
    float squash;
    float travel;
    float jig;
    float originX;
    float originY;
    float flipShift;
    float twinkle;
    float floats;
};

// natural and mirrored drawing, or the swish's three pictures
layout(binding = 1) uniform sampler2D tex0;
layout(binding = 2) uniform sampler2D tex1;
layout(binding = 3) uniform sampler2D tex2;

void main() {
    // all three are read and one is kept, so the texture reads stay outside a branch (mipmap levels need that)
    vec4 c0 = texture(tex0, coord);
    vec4 c1 = texture(tex1, coord);
    vec4 c2 = texture(tex2, coord);
    vec4 c = frame < 0.5 ? c0 : (frame < 1.5 ? c1 : c2);
    // pictures are premultiplied, like Image's
    fragColor = c * (alpha * qt_Opacity);
}
