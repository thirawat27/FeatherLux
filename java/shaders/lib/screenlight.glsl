// FeatherLux - works out the light of the moment once per full-screen pass, in the vertex stage,
// instead of again for every pixel. Requires environment.
#ifndef FL_SCREEN_LIGHT
#define FL_SCREEN_LIGHT

#ifdef FL_VERTEX
flat out vec3 vLightDir;
flat out vec3 vSunDir;
flat out vec3 vDirect;
flat out vec3 vAmbient;
flat out vec3 vZenith;
flat out vec3 vHorizon;
flat out vec3 vGlow;
flat out float vLowSun;
flat out float vMist;

void sendEnvironment() {
    Environment env = getEnvironment();
    vLightDir = env.lightDir;
    vSunDir = env.sunDir;
    vDirect = env.direct;
    vAmbient = env.ambient;
    vZenith = env.zenith;
    vHorizon = env.horizon;
    vGlow = env.glow;
    vLowSun = env.lowSun;
    vMist = env.mist;
}
#else
flat in vec3 vLightDir;
flat in vec3 vSunDir;
flat in vec3 vDirect;
flat in vec3 vAmbient;
flat in vec3 vZenith;
flat in vec3 vHorizon;
flat in vec3 vGlow;
flat in float vLowSun;
flat in float vMist;

Environment sentEnvironment() {
    return Environment(vLightDir, vSunDir, vDirect, vAmbient, vZenith, vHorizon, vGlow, vLowSun, vMist);
}
#endif

#endif
