// FeatherLux - noise lookups in textures/noise.png, made by tools/build_noise.py.
// red: random lattice, green: the same lattice one layer deeper, blue: soft cloud pattern.
#ifndef FL_NOISE
#define FL_NOISE

uniform sampler2D noisetex;

// Smooth 3D noise from one lookup, 0..1.
float latticeNoise(vec3 p) {
    vec3 cell = floor(p);
    vec3 f = p - cell;
    f = f * f * (3.0 - 2.0 * f);
    vec2 uv = cell.xy + vec2(37.0, 17.0) * mod(cell.z, 256.0) + f.xy + 0.5;
    vec2 layers = textureLod(noisetex, uv / 256.0, 0.0).rg;
    return mix(layers.x, layers.y, f.z);
}

// Soft pattern that repeats every 1.0, evenly spread over 0..1.
float softNoise(vec2 uv) {
    return textureLod(noisetex, uv, 0.0).b;
}

#endif
