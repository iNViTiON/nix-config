// Keyframe tables ported from the Plymouth theme (../boot-animation/mitch-theme/mitch.script), so the login screen
// and the lock screen move exactly like the boot splash. Only data: anim-tables.py pastes these into sprite.vert at
// build time, and the shader does the movement (ease, hopAt, jigAt, xAt).
// Phase u is 0..1 over one hop. Height is 0..1 of the jump, squash is (sy - 1) in units of the sprite's q.
// The last column of HOP is the easing into the next row: 0 smooth, 1 out (rise), 2 in (fall).
var HOP = [
  [0.00, 0.00,  0.00, 0], [0.10, 0.00, -0.30, 0], [0.20, 0.00,  0.25, 0], [0.30, 0.00,  0.00, 2],
  [0.42, 0.00, -1.60, 1], [0.48, 0.35,  1.10, 1], [0.60, 1.00,  0.30, 2], [0.72, 0.20,  0.45, 2],
  [0.76, 0.00, -1.90, 1], [0.83, 0.00,  0.80, 0], [0.90, 0.00, -0.40, 0], [1.00, 0.00,  0.00, 0]
];
// jiggle in place (flat): squash over one cycle
var JIG = [[0.00, 0.0], [0.25, -1.0], [0.50, 0.0], [0.75, 1.0], [1.00, 0.0]];
// sideways travel over two hops: 0 home, 1 the full distance
var X   = [[0.00, 0], [0.21, 0], [0.38, 1], [0.71, 1], [0.88, 0], [1.00, 0]];
