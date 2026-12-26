// FeatherLux - turns screen positions into world positions and back.
#ifndef FL_SPACE
#define FL_SPACE

uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelView;

vec3 viewFromScreen(vec2 uv, float depth) {
    vec4 p = gbufferProjectionInverse * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
    return p.xyz / p.w;
}

vec3 sceneFromView(vec3 view) {
    return (gbufferModelViewInverse * vec4(view, 1.0)).xyz;
}

vec3 screenFromView(vec3 view) {
    vec4 p = gbufferProjection * vec4(view, 1.0);
    return p.xyz / p.w * 0.5 + 0.5;
}

// Distance along the view axis, in blocks.
float linearDepth(float depth) {
    vec2 zw = mat2(gbufferProjectionInverse[2].zw, gbufferProjectionInverse[3].zw) * vec2(depth * 2.0 - 1.0, 1.0);
    return -zw.x / zw.y;
}

// Unit normals stored in two channels (octahedral map).
vec2 packNormal(vec3 n) {
    n.xy /= abs(n.x) + abs(n.y) + abs(n.z);
    vec2 folded = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
    return (n.z >= 0.0 ? n.xy : folded) * 0.5 + 0.5;
}

vec3 unpackNormal(vec2 p) {
    p = p * 2.0 - 1.0;
    vec3 n = vec3(p, 1.0 - abs(p.x) - abs(p.y));
    float back = max(-n.z, 0.0);
    n.x += n.x >= 0.0 ? -back : back;
    n.y += n.y >= 0.0 ? -back : back;
    return normalize(n);
}

#endif
