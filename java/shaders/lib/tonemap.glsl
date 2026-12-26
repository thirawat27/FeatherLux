// FeatherLux - maps scene light to the display range.
#ifndef FL_TONEMAP
#define FL_TONEMAP

// Soft shoulder. Darks keep their colour, highlights drift gently to white.
vec3 featherCurve(vec3 c) {
    const float WHITE = 5.5;
    c *= 1.18;
    float l = luminance(c);
    float mapped = l * (1.0 + l / (WHITE * WHITE)) / (1.0 + l);
    vec3 keepHue = c * (mapped / max(l, 0.0001));
    vec3 perChannel = c * (1.0 + c / (WHITE * WHITE)) / (1.0 + c);
    vec3 mappedColour = mix(keepHue, perChannel, 0.82 * smoothstep(0.05, 0.80, mapped));
    // Airy blacks: a trace of the cool shadow colour, never pure black.
    return saturate(mappedColour * 0.992 + SHADOW_NOON * 0.0035);
}

// Works on linear display colour, 0..1.
vec3 grade(vec3 c) {
    // Soft S-curve around middle grey.
    vec3 curve = pow(max(c, vec3(0.0)) / 0.18, vec3(1.10 * CONTRAST)) * 0.18;
    c = curve / (1.0 + max(curve - 0.62, vec3(0.0)) * 0.55);
    // Teal shade against warm light.
    float l = luminance(c);
    c *= mix(vec3(0.93, 1.01, 1.06), vec3(1.035, 1.0, 0.965), smoothstep(0.02, 0.45, l));
    return saturate(mix(vec3(l), c, 1.10 * SATURATION));
}

#endif
