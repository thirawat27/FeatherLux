// FeatherLux - follows a mirrored ray across the picture.
// Requires space, common, settings.
#ifndef FL_REFLECTION
#define FL_REFLECTION

// Returns colour and, in alpha, how sure the hit is.
vec4 traceScreen(vec3 origin, vec3 direction, float noise, sampler2D picture, sampler2D depths) {
    float reach = 96.0;
    if (direction.z > 0.0) reach = min(reach, (-origin.z - 0.06) / direction.z);
    if (reach <= 0.0) return vec4(0.0);

    float last = 0.0;
    bool front = true;
    for (int i = 0; i < SSR_STEPS; i++) {
        float f = (float(i) + noise) / float(SSR_STEPS);
        float t = reach * f * f + 0.10;
        vec3 view = origin + direction * t;
        vec3 at = screenFromView(view);
        if (at.x < 0.0 || at.x > 1.0 || at.y < 0.0 || at.y > 1.0) return vec4(0.0);
        float gap = -view.z - linearDepth(textureLod(depths, at.xy, 0.0).r);
        // Only a step from in front of the scenery to behind it can hold a crossing.
        if (gap > 0.0 && front) {
            // Close in on the exact crossing.
            float low = last;
            float high = t;
            for (int j = 0; j < 5; j++) {
                float middle = (low + high) * 0.5;
                view = origin + direction * middle;
                at = screenFromView(view);
                if (-view.z > linearDepth(textureLod(depths, at.xy, 0.0).r)) high = middle;
                else low = middle;
            }
            float depth = textureLod(depths, at.xy, 0.0).r;
            float miss = abs(-view.z - linearDepth(depth));
            if (miss < 0.6 + t * 0.05 && !flIsSky(depth)) {
                vec2 border = smoothstep(vec2(0.0), vec2(0.09), at.xy) * smoothstep(vec2(1.0), vec2(0.91), at.xy);
                float sure = border.x * border.y * smoothstep(96.0, 70.0, t);
                return vec4(textureLod(picture, at.xy, 0.0).rgb, sure);
            }
        }
        front = gap <= 0.0;
        last = t;
    }
    return vec4(0.0);
}

#endif
