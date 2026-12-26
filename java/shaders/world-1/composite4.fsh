#version 330 core
#define FL_FRAGMENT
#define FL_NETHER
#define FL_BLOOM_FIRST
const float sunPathRotation = -30.0; /* fixed per dimension */
#include "/program/bloom.glsl"
