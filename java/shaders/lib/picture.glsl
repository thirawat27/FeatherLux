// FeatherLux - the picture of the pass before. TAA leaves it in colortex6 alone, so it is not written twice.
#ifndef FL_PICTURE
#define FL_PICTURE

#if defined TAA && !(defined FL_AFTER_MOTION && defined MOTION_BLUR)
uniform sampler2D colortex6;
vec4 picture(vec2 uv) { return texture(colortex6, uv); }
vec4 pictureAt(vec2 uv, float level) { return textureLod(colortex6, uv, level); }
#else
uniform sampler2D colortex0;
vec4 picture(vec2 uv) { return texture(colortex0, uv); }
vec4 pictureAt(vec2 uv, float level) { return textureLod(colortex0, uv, level); }
#endif

#endif
