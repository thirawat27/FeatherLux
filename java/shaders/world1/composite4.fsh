#version 330 core
#define FL_FRAGMENT
#define FL_END
#define FL_BLOOM_FIRST
const float sunPathRotation = -69.0; /* fixed per dimension */
#include "/program/bloom.glsl"
