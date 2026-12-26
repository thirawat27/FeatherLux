// Draws pictures of the pack as places: they have depth, the visitor can light them, and one can turn into the next.
// Every picture comes with a relief that tools/build_showcase.py writes; see Simulator.relief for the format.

export const STILL = matchMedia("(prefers-reduced-motion: reduce)");
export const MOST_TORCHES = 6;

const VERTEX = `#version 300 es
out vec2 screen;
void main() {
  screen = vec2(gl_VertexID & 1, gl_VertexID >> 1) * 2.0;
  gl_Position = vec4(screen * 2.0 - 1.0, 0.0, 1.0);
}`;

// Shared by both stages of the picture shader.
const RELIEF = `
const vec2 LENS = vec2(16.0 / 9.0, 1.0) * 0.70020754;  // tangent of half the 70 degree view

// How far away, 0..1 on a logarithmic scale, and which way the surface faces.
vec2 raw(sampler2D relief, vec2 at) {
  ivec2 size = textureSize(relief, 0);
  ivec2 cell = clamp(ivec2(vec2(at.x, 1.0 - at.y) * vec2(size)), ivec2(0), size - 1);
  ivec2 bits = ivec2(texelFetch(relief, cell, 0).rg * 255.0 + 0.5);
  return vec2(float(bits.r * 16 + (bits.g >> 4)) / 4095.0, float(bits.g & 15));
}

// The same with the distance in blocks.
vec2 read(sampler2D relief, vec2 at) {
  vec2 found = raw(relief, at);
  return vec2(0.3 * pow(400.0 / 0.3, found.x), found.y);
}

vec3 place(vec2 at, float away) { return vec3((at * 2.0 - 1.0) * LENS, -1.0) * away; }

vec3 facing(float kind, mat3 camera) {
  if (kind > 7.5) return camera[1];
  if (kind > 6.5) return vec3(0.0);
  int k = int(kind + 0.5) - 1;
  vec3 n = vec3(0.0);
  n[k / 2] = (k & 1) == 0 ? 1.0 : -1.0;
  return camera * n;
}`;

const LAMPS_VERTEX = `#version 300 es
precision highp float;
precision highp int;
uniform highp sampler2D reliefA, reliefB;
uniform mat3 cameraA, cameraB;
uniform float time;
uniform vec3 cursor;                    // place in the picture, strength
uniform vec4 torches[${MOST_TORCHES}];  // place in the picture, strength, picture: 0 = A, 1 = B, 0.5 = both
out vec2 screen;
flat out vec4 handA, handB;             // the light at the pointer: place in the view, strength
flat out vec4 lamp[${MOST_TORCHES}];    // the torches, the same way
${RELIEF}
float flicker(float seed) {
  return 0.90 + 0.07 * sin(time * 7.3 + seed * 40.0) + 0.05 * sin(time * 17.1 + seed * 90.0);
}
vec4 hand(sampler2D relief) {
  vec2 there = read(relief, cursor.xy);
  return cursor.z > 0.0 && there.y > 0.5 ? vec4(place(cursor.xy, max(there.x - 1.1, there.x * 0.7)), 1.6 * cursor.z * flicker(0.0)) : vec4(0.0);
}
void main() {
  screen = vec2(gl_VertexID & 1, gl_VertexID >> 1) * 2.0;
  gl_Position = vec4(screen * 2.0 - 1.0, 0.0, 1.0);
  handA = hand(reliefA);
  handB = hand(reliefB);
  for (int i = 0; i < ${MOST_TORCHES}; i++) {
    lamp[i] = vec4(0.0);
    if (torches[i].z <= 0.0) continue;
    bool second = torches[i].w > 0.75;
    vec2 there = second ? read(reliefB, torches[i].xy) : read(reliefA, torches[i].xy);
    if (there.y < 0.5) continue;
    mat3 camera = second ? cameraB : cameraA;
    lamp[i] = vec4(place(torches[i].xy, there.x) + facing(there.y, camera) * 0.35 + camera[1] * 0.5, 4.0 * torches[i].z * flicker(float(i) + 1.0));
  }
}`;

const FRAGMENT = `#version 300 es
precision highp float;
precision highp int;
in vec2 screen;
flat in vec4 handA, handB, lamp[${MOST_TORCHES}];
out vec4 result;

uniform highp sampler2D pictureA, pictureB, reliefA, reliefB, letters;
uniform sampler2D distances;           // how far away picture A is, blurred
uniform mat3 cameraA, cameraB;          // world to view
uniform float darkA, darkB;             // how much a torch shows, 0..1
uniform float blend, samePlace, time, aspect, focus;
uniform vec2 sway;
uniform vec3 cursor;
uniform vec4 torches[${MOST_TORCHES}];
uniform vec4 letterBox;                 // place and size on the screen; size 0 = no letters
uniform vec2 letterCells;
uniform vec3 letterTint;
uniform float letterShow;

const vec3 FLAME = vec3(1.0, 0.4564, 0.1119);
${RELIEF}

float hash(vec2 p) {
  vec3 q = fract(vec3(p.xyx) * 0.1031);
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}

float cloudy(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

vec3 shine(vec3 spot, vec3 normal, vec3 lamp, float strength) {
  vec3 way = lamp - spot;
  float far = length(way);
  float turned = dot(normal, normal) < 0.5 ? 0.7 : max(dot(normal, way / far), 0.0) * 0.92 + 0.08;
  return FLAME * strength * turned * smoothstep(17.0, 0.0, far) / (0.35 + 0.16 * far * far);
}

// Gives the colour in rgb and 1 in a where the sky is open. "later" is the same place at another hour.
vec4 look(sampler2D picture, sampler2D later, float hour, sampler2D relief, mat3 camera, vec4 hand, float dark, float which, vec2 uv) {
  // Near things follow the pointer more than far ones.
  vec2 at = uv;
  for (int i = 0; i < 3; i++) at = uv + sway * (1.0 / (1.0 + 0.10 * read(relief, at).x) - 0.12);
  vec2 here = read(relief, at);
  bool sky = here.y < 0.5;
  vec3 spot = place(at, here.x);
  vec2 bend = vec2(0.0);
  if (here.y > 7.5) {
    // Water keeps moving; less far away, where a wave is smaller than a pixel.
    vec3 w = spot * camera;
    float a = sin(w.x * 2.1 + time * 1.5 + sin(w.z * 1.3 + time * 0.7)) + sin(w.z * 2.7 - time * 1.2 + w.x * 0.8);
    bend = vec2(a * 0.0014, a * 0.0026) / (1.0 + here.x * 0.05);
    if (raw(relief, at + bend).y < 7.5) bend = vec2(0.0);
  }
  vec2 from = vec2(at.x + bend.x, 1.0 - at.y - bend.y);
  vec3 shown = textureLod(picture, from, 0.0).rgb;
  vec3 colour = shown * shown;
  if (hour > 0.0) {
    vec3 then = textureLod(later, from, 0.0).rgb;
    colour = mix(colour, then * then, hour);
    shown = mix(shown, then, hour);
  }
  if (!sky && dark > 0.0) {
    vec3 normal = facing(here.y, camera);
    vec3 light = hand.w > 0.0 ? shine(spot, normal, hand.xyz, hand.w) : vec3(0.0);
    for (int i = 0; i < ${MOST_TORCHES}; i++) {
      if (lamp[i].w <= 0.0 || abs(torches[i].w - which) > 0.5) continue;
      vec3 stand = lamp[i].xyz;
      light += shine(spot, normal, stand, lamp[i].w);
      // The torch itself: a stick and a square flame, larger than in the game so that it shows from afar.
      vec2 on = (stand.xy / -stand.z / LENS) * 0.5 + 0.5;
      vec2 q = (at - on) * 2.0 * LENS * -stand.z * 9.0;
      if (here.x > -stand.z - 0.6 && abs(q.x) < 1.0 && q.y > -9.0 && q.y < 1.0)
        colour = q.y > -1.0 ? vec3(1.0, 0.86, 0.45) * 1.2 : vec3(0.16, 0.085, 0.035);
    }
    // The picture is already lit, so its own shade stands in for the colour of the block.
    vec3 block = mix(shown, vec3(dot(shown, vec3(0.3, 0.6, 0.1))), 0.35);
    colour += block * light * dark * 1.5;
  }
  return vec4(colour, sky ? 1.0 : 0.0);
}

// Letters made of blocks, standing in the sky behind the land.
vec3 write(vec3 colour) {
  if (letterBox.z <= 0.0) return colour;
  // The sky is a little deeper behind the name, so that bright clouds do not swallow it.
  vec2 off = max(abs(screen - letterBox.xy - letterBox.zw * 0.5) - letterBox.zw * 0.5, 0.0) * vec2(aspect, 1.0);
  colour *= 1.0 - 0.34 * letterShow * exp(-dot(off, off) * 70.0);
  vec2 p = (screen - letterBox.xy) / letterBox.zw * letterCells;
  if (p.x < 0.0 || p.y < 0.0 || p.x >= letterCells.x || p.y >= letterCells.y) return colour;
  vec2 cell = floor(p);
  if (texelFetch(letters, ivec2(cell.x, letterCells.y - 1.0 - cell.y), 0).r < 0.5) return colour;
  float grain = hash(cell + 3.0);
  float grown = smoothstep(0.0, 1.0, letterShow * 2.4 - cell.x / letterCells.x - grain * 0.4);
  if (grown < 0.01) return colour;
  float unit = letterBox.w / letterCells.y, pixel = fwidth(p.x);
  vec2 pointer = (cursor.xy - 0.5) / 0.96 * vec2(max(16.0 / 9.0 / aspect, 1.0), max(aspect * 9.0 / 16.0, 1.0)) + 0.5 - vec2(focus, 0.0);
  vec2 away = (letterBox.xy + (cell + 0.5) / letterCells * letterBox.zw - pointer) * vec2(aspect, 1.0) / unit;
  float near = cursor.z * exp(-dot(away, away) * 0.07);
  // At rest the blocks touch and read as solid letters; around the pointer they come apart and warm up.
  float half_ = (0.5 + 1.6 * pixel) * grown * (1.0 - 0.45 * near);
  float round_ = half_ * near * 0.6;
  vec2 q = abs(p - cell - 0.5) - half_ + round_;
  float edge = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - round_;
  float height = p.y / letterCells.y;
  vec3 tint = mix(letterTint * letterTint * 0.80, letterTint, smoothstep(0.0, 0.9, height)) + FLAME * near * 0.7;
  return mix(colour, tint, smoothstep(0.0, -1.5 * pixel, edge) * grown);
}

void main() {
  vec2 cover = vec2(min(aspect * 9.0 / 16.0, 1.0), min(16.0 / 9.0 / aspect, 1.0));
  vec2 uv = (screen - 0.5 + vec2(focus, 0.0)) * cover * 0.96 + 0.5;
  vec4 colour;
  if (samePlace > 0.5) colour = look(pictureA, pictureB, blend, reliefA, cameraA, handA, mix(darkA, darkB, blend), 0.0, uv);
  else if (blend <= 0.0) colour = look(pictureA, pictureA, 0.0, reliefA, cameraA, handA, darkA, 0.0, uv);
  else if (blend >= 1.0) colour = look(pictureB, pictureB, 0.0, reliefB, cameraB, handB, darkB, 1.0, uv);
  else {
    // Step forward into the next place: light opens it from the horizon towards the eye.
    float t = blend * blend * (3.0 - 2.0 * blend);
    vec2 before = (uv - 0.5) / (1.0 + 0.16 * t) + 0.5, after = (uv - 0.5) / mix(0.97, 1.0, t) + 0.5;
    vec2 p = screen * vec2(aspect, 1.0);
    float order = 0.62 * (1.0 - textureLod(distances, vec2(before.x, 1.0 - before.y), 0.0).r) + 0.38 * mix(cloudy(p * 2.2 + 7.0), cloudy(p * 5.1), 0.3);
    float open = smoothstep(0.0, 1.0, (t * 1.6 - order) / 0.6);
    vec4 a = open < 1.0 ? look(pictureA, pictureA, 0.0, reliefA, cameraA, handA, darkA, 0.0, before) : vec4(0.0);
    vec4 b = open > 0.0 ? look(pictureB, pictureB, 0.0, reliefB, cameraB, handB, darkB, 1.0, after) : vec4(0.0);
    colour = mix(a, b, open);
    colour.rgb += (colour.rgb * 0.7 + vec3(0.05, 0.036, 0.024)) * open * (1.0 - open) * 1.6;
  }
  if (colour.a > 0.5) colour.rgb = write(colour.rgb);
  vec3 c = colour.rgb;
  c = mix(c, 1.0 - exp(-c), smoothstep(0.7, 1.6, max(c.r, max(c.g, c.b))));
  result = vec4(sqrt(c) + (hash(gl_FragCoord.xy) - 0.5) / 255.0, 1.0);
}`;

export function build(gl, vertex, fragment) {
  const program = gl.createProgram();
  for (const [kind, text] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]]) {
    const shader = gl.createShader(kind);
    gl.shaderSource(shader, text);
    gl.compileShader(shader);
    gl.attachShader(program, shader);
    if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS) && !gl.isContextLost()) throw new Error(gl.getShaderInfoLog(shader));
  }
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS) && !gl.isContextLost()) throw new Error(gl.getProgramInfoLog(program));
  const uniforms = {};
  for (let i = 0; i < gl.getProgramParameter(program, gl.ACTIVE_UNIFORMS); i++) {
    const name = gl.getActiveUniform(program, i).name.replace("[0]", "");
    uniforms[name] = gl.getUniformLocation(program, name);
  }
  return { program, uniforms };
}

// Exact bytes of a picture; an <img> may change them to fit the screen's colours.
export async function pixels(address) {
  const answer = await fetch(address);
  if (!answer.ok) throw new Error(`${address}: ${answer.status}`);
  return createImageBitmap(await answer.blob(), { colorSpaceConversion: "none", premultiplyAlpha: "none" });
}

// A small, soft copy of the distances in a relief. Places open along it, so no hard outline may be left in it.
function soften(image) {
  const w = 160, h = 90, canvas = new OffscreenCanvas(w, h), brush = canvas.getContext("2d");
  brush.imageSmoothingEnabled = false;
  brush.drawImage(image, 0, 0, w, h);
  let from = Float32Array.from({ length: w * h }, (_, i) => i), to = new Float32Array(w * h);
  const bytes = brush.getImageData(0, 0, w, h).data;
  from = from.map((i) => bytes[i * 4]);
  for (const [step, size, lines, next] of [[1, w, h, w], [w, h, w, 1], [1, w, h, w], [w, h, w, 1]]) { // along, then across, twice
    for (let line = 0; line < lines; line++) for (let i = 0; i < size; i++) {
      let sum = 0;
      for (let k = -7; k <= 7; k++) sum += from[line * next + Math.min(Math.max(i + k, 0), size - 1) * step];
      to[line * next + i * step] = sum / 15;
    }
    [from, to] = [to, from];
  }
  return { w, h, data: Uint8Array.from(from) };
}

// Calls draw(seconds since the last frame) while the canvas is on the screen.
// On a slow computer it lowers the resolution step by step, down to half.
export function animate(canvas, draw) {
  let running = false, last = 0, usual = 0.016;
  canvas.detail = 1;
  const step = (now) => {
    if (!running) return;
    const passed = Math.min((now - last) / 1000, 0.1);
    draw(passed);
    usual += (passed - usual) * 0.03;
    if (usual > 0.028 && canvas.detail > 0.5) {
      canvas.detail = Math.max(canvas.detail - 0.17, 0.5);
      usual = 0.016;
    }
    last = now;
    requestAnimationFrame(step);
  };
  new IntersectionObserver(([entry]) => {
    if (entry.isIntersecting === running) return;
    running = entry.isIntersecting;
    last = performance.now();
    if (running) requestAnimationFrame(step);
  }).observe(canvas);
}

export function fit(canvas, most) {
  const scale = Math.min(devicePixelRatio, 1.5, Math.sqrt(most / Math.max(canvas.clientWidth * canvas.clientHeight, 1))) * (canvas.detail ?? 1);
  const width = Math.max(Math.round(canvas.clientWidth * scale), 1), height = Math.max(Math.round(canvas.clientHeight * scale), 1);
  if (canvas.width !== width || canvas.height !== height) Object.assign(canvas, { width, height });
}

export class Scene {
  /** pictures: [{ picture, relief, dark, focus }]. Throws when the browser cannot draw it. */
  constructor(canvas, pictures, { samePlace = false } = {}) {
    this.canvas = canvas;
    this.pictures = pictures;
    this.samePlace = samePlace; // all pictures show one place at different hours; the last leads back to the first
    this.position = 0;          // 1.5 is halfway between the second and the third picture
    this.torches = [];
    this.pointer = { x: 0.5, y: 0.5, strength: 0, wanted: 0 };
    this.sway = [0, 0];
    this.letterShow = STILL.matches ? 1 : 0;
    this.letterTint = [1, 1, 1];
    this.time = 0;
    this.stored = new Map();
    const gl = this.gl = canvas.getContext("webgl2", { alpha: false, antialias: false, powerPreference: "high-performance" });
    if (!gl) throw new Error("WebGL 2 is not available");
    Object.assign(this, build(gl, LAMPS_VERTEX, FRAGMENT));
    this.letters = null;
    this.letterTexture = gl.createTexture();
    canvas.addEventListener("webglcontextlost", () => this.onlost?.());
    this.listen();
  }

  async get(address, exact) {
    if (!this.stored.has(address)) {
      this.stored.set(address, null);
      try {
        const [image, camera] = await Promise.all([pixels(address), exact ? fetch(address.replace(/webp$/, "json")).then((r) => r.json()) : null]);
        const gl = this.gl, texture = gl.createTexture();
        gl.activeTexture(gl.TEXTURE7);
        gl.bindTexture(gl.TEXTURE_2D, texture);
        gl.pixelStorei(gl.UNPACK_COLORSPACE_CONVERSION_WEBGL, gl.NONE);
        gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, gl.RGBA, gl.UNSIGNED_BYTE, image);
        const filter = exact ? gl.NEAREST : gl.LINEAR;
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, filter);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, filter);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
        let soft = null;
        if (exact && !this.samePlace) {
          const { w, h, data } = soften(image);
          soft = gl.createTexture();
          gl.bindTexture(gl.TEXTURE_2D, soft);
          gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1);
          gl.texImage2D(gl.TEXTURE_2D, 0, gl.R8, w, h, 0, gl.RED, gl.UNSIGNED_BYTE, data);
          for (const [name, value] of [["MIN_FILTER", gl.LINEAR], ["MAG_FILTER", gl.LINEAR], ["WRAP_S", gl.CLAMP_TO_EDGE], ["WRAP_T", gl.CLAMP_TO_EDGE]]) gl.texParameteri(gl.TEXTURE_2D, gl[`TEXTURE_${name}`], value);
        }
        this.stored.set(address, { texture, camera, soft });
      } catch (problem) {
        console.warn("Picture:", problem);
        setTimeout(() => this.stored.delete(address), 4000); // try again later
      }
    }
    return this.stored.get(address);
  }

  ready(index) {
    const entry = this.pictures[index];
    if (!entry) return null;
    this.get(entry.picture);
    this.get(entry.relief, true);
    const picture = this.stored.get(entry.picture), relief = this.stored.get(entry.relief);
    return picture && relief ? { ...entry, index, texture: picture.texture, map: relief.texture, soft: relief.soft, camera: relief.camera } : null;
  }

  // From a point on the screen to a point in the picture.
  spot(event) {
    const box = this.canvas.getBoundingClientRect();
    const aspect = box.width / box.height;
    const x = (event.clientX - box.left) / box.width - 0.5 + this.focus, y = 0.5 - (event.clientY - box.top) / box.height;
    return [x * Math.min(aspect * 9 / 16, 1) * 0.96 + 0.5, y * Math.min(16 / 9 / aspect, 1) * 0.96 + 0.5];
  }

  get focus() { // narrow screens show the part of the picture that matters
    const box = this.canvas;
    if (box.clientWidth / box.clientHeight >= 1.2) return 0;
    const [a, b, f] = this.pair();
    return (this.pictures[a].focus ?? 0) * (1 - f) + (this.pictures[b].focus ?? 0) * f;
  }

  pair() {
    const count = this.pictures.length;
    const at = Math.min(Math.max(this.position, 0), this.samePlace ? count - 0.001 : count - 1), a = Math.floor(at);
    return [a, this.samePlace ? (a + 1) % count : Math.min(a + 1, count - 1), at - a];
  }

  listen() {
    const frame = this.canvas.parentElement;
    frame.addEventListener("pointermove", (event) => {
      if (event.pointerType === "touch") return;
      [this.pointer.x, this.pointer.y] = this.spot(event);
      this.pointer.wanted = 1;
    });
    frame.addEventListener("pointerleave", () => { this.pointer.wanted = 0; });
    frame.addEventListener("click", (event) => {
      if (event.target.closest("a, button, input, select, label")) return;
      const [a, b, f] = this.pair();
      const [x, y] = this.spot(event);
      this.torches.push({ x, y, picture: this.samePlace ? -1 : f < 0.5 ? a : b, age: 0 });
      if (this.torches.length > MOST_TORCHES) this.torches.shift();
    });
  }

  start() {
    this.ready(this.pair()[0]);
    animate(this.canvas, (passed) => this.draw(passed));
  }

  /** Loads every picture, the closest first, so that none has to be waited for while the visitor moves. */
  async warm() {
    const here = this.position, order = this.pictures.map((_, i) => i).sort((a, b) => Math.abs(a - here) - Math.abs(b - here));
    for (const i of order) await Promise.all([this.get(this.pictures[i].picture), this.get(this.pictures[i].relief, true)]);
  }

  setLetters({ rows, box }) {
    const gl = this.gl, width = rows[0].length;
    this.letters = { box, cells: [width, rows.length] };
    gl.activeTexture(gl.TEXTURE4);
    gl.bindTexture(gl.TEXTURE_2D, this.letterTexture);
    gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.R8, width, rows.length, 0, gl.RED, gl.UNSIGNED_BYTE, Uint8Array.from(rows.join(""), (c) => (c === "#" ? 255 : 0)));
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.NEAREST);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.NEAREST);
  }

  draw(passed) {
    const { gl, uniforms: u, canvas, pointer } = this;
    this.before?.(passed);
    let [a, b, f] = this.pair();
    let first = this.ready(a), second = f > 0 ? this.ready(b) : null;
    if (!first) {
      // Not loaded yet: stay on the last place that was shown.
      first = second ?? this.last;
      second = null;
      if (!first) return;
    }
    if (!second) f = 0;
    this.last = f > 0.5 ? second : first;
    second ??= first;

    const still = STILL.matches;
    if (!still) this.time += passed;
    pointer.strength += (pointer.wanted - pointer.strength) * Math.min(passed * 6, 1);
    const drift = still ? [0, 0] : pointer.wanted ? [(pointer.x - 0.5) * -0.05, (pointer.y - 0.5) * -0.03]
      : [Math.sin(this.time * 0.35) * 0.012, Math.sin(this.time * 0.27) * 0.006];
    this.sway = this.sway.map((v, i) => v + (drift[i] - v) * Math.min(passed * 3, 1));
    this.letterShow = Math.min(this.letterShow + passed * 0.6, 1);

    fit(canvas, 2.4e6);
    gl.viewport(0, 0, canvas.width, canvas.height);
    gl.useProgram(this.program);
    [["pictureA", first.texture], ["reliefA", first.map], ["pictureB", second.texture], ["reliefB", second.map], ["letters", this.letterTexture], ["distances", first.soft]].forEach(([name, texture], unit) => {
      gl.activeTexture(gl.TEXTURE0 + unit);
      gl.bindTexture(gl.TEXTURE_2D, texture);
      gl.uniform1i(u[name], unit);
    });
    gl.uniformMatrix3fv(u.cameraA, true, first.camera);
    gl.uniformMatrix3fv(u.cameraB, true, second.camera);
    gl.uniform1f(u.darkA, first.dark);
    gl.uniform1f(u.darkB, second.dark);
    gl.uniform1f(u.blend, f);
    gl.uniform1f(u.samePlace, this.samePlace ? 1 : 0);
    gl.uniform1f(u.time, this.time);
    gl.uniform1f(u.aspect, canvas.clientWidth / canvas.clientHeight);
    gl.uniform1f(u.focus, this.focus);
    gl.uniform2f(u.sway, ...this.sway);
    gl.uniform3f(u.cursor, pointer.x, pointer.y, pointer.strength < 0.01 ? 0 : pointer.strength);
    const lamps = new Float32Array(MOST_TORCHES * 4);
    let used = 0;
    for (const torch of this.torches) {
      torch.age += passed;
      const strength = Math.min(torch.age * 4, 1);
      if (torch.picture === -1) {
        // The same place at every hour: light both pictures of a cross-fade.
        lamps.set([torch.x, torch.y, strength, 0.5], used++ * 4);
      } else if (torch.picture === first.index || torch.picture === second.index) {
        lamps.set([torch.x, torch.y, strength, torch.picture === first.index ? 0 : 1], used++ * 4);
      }
    }
    gl.uniform4fv(u.torches, lamps);
    gl.uniform4f(u.letterBox, ...(this.letters?.box ?? [0, 0, 0, 0]));
    gl.uniform2f(u.letterCells, ...(this.letters?.cells ?? [1, 1]));
    gl.uniform3f(u.letterTint, ...this.letterTint);
    gl.uniform1f(u.letterShow, this.letterShow);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    if (!this.shown) {
      this.shown = true;
      canvas.classList.add("ready");
    }
  }
}

// ---------------------------------------------------------------- the End, live

/** Runs the pack's own End sky, copied by tools/build_java.py into end-sky.glsl. */
export async function openSky(canvas) {
  const [code, noise] = await Promise.all([fetch("assets/end-sky.glsl").then((r) => {
    if (!r.ok) throw new Error(`end-sky.glsl: ${r.status}`);
    return r.text();
  }), pixels("assets/noise.png")]);
  const gl = canvas.getContext("webgl2", { alpha: false, antialias: false });
  if (!gl) throw new Error("WebGL 2 is not available");
  const { program, uniforms: u } = build(gl, VERTEX, `#version 300 es
precision highp float;
precision highp int;
in vec2 screen;
out vec4 result;
uniform float frameTimeCounter;
uniform vec2 turn;
uniform vec3 lens;  // aspect, tangent of half the view, share of the picture to the left of the hole
#define saturate(x) clamp(x, 0.0, 1.0)
${code}
const vec3 HOLE = vec3(0.0, 0.17364818, -0.98480775);
void main() {
  vec2 p = (screen * 2.0 - 1.0 - vec2(lens.z, 0.0)) * vec2(lens.x, 1.0) * lens.y;
  vec3 dir = normalize(vec3(p, -1.0));
  float c = cos(turn.y), s = sin(turn.y);
  dir = vec3(dir.x, c * dir.y - s * dir.z, s * dir.y + c * dir.z);
  c = cos(turn.x); s = sin(turn.x);
  dir = vec3(c * dir.x - s * dir.z, dir.y, s * dir.x + c * dir.z);
  // The rest of the pack's End sky: a soft gradient, then exposure.
  float rise = 1.0 - max(dir.y, 0.0);
  vec3 zenith = END_INDIGO * vec3(0.42, 0.22, 0.42), horizon = mix(END_VIOLET, END_HAZE, 0.14) * vec3(0.58, 0.42, 0.56);
  float near = 0.5 + 0.5 * dot(dir, HOLE);
  vec3 colour = mix(zenith, horizon, rise * rise * rise * sqrt(rise));
  colour += SUN_DAWN * 0.10 * (0.55 * pow(near, 6.0) * exp(-abs(dir.y) * 4.5) + 0.45 * pow(near, 40.0));
  colour = max(colour + blackHole(dir, HOLE, colour), 0.0);
  colour = 1.0 - exp(-colour * 1.35);
  result = vec4(pow(colour, vec3(1.0 / 2.2)) + (hash13(vec3(gl_FragCoord.xy, 1.0)) - 0.5) / 255.0, 1.0);
}`);
  gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
  gl.pixelStorei(gl.UNPACK_COLORSPACE_CONVERSION_WEBGL, gl.NONE);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGB8, gl.RGB, gl.UNSIGNED_BYTE, noise);
  gl.generateMipmap(gl.TEXTURE_2D);

  const sky = { turn: [0, 0.174], speed: [0, 0], zoom: 0, held: false };
  let time = 40;
  const move = (x, y) => {
    const scale = 1.6 / canvas.clientHeight * (1 - sky.zoom * 0.7);
    sky.speed = [x * scale * 60, y * scale * 60];
    sky.turn[0] += x * scale;
    sky.turn[1] += y * scale;
  };
  canvas.addEventListener("pointerdown", (event) => {
    sky.held = true;
    canvas.setPointerCapture(event.pointerId);
  });
  canvas.addEventListener("pointermove", (event) => { if (sky.held) move(event.movementX, event.movementY); });
  for (const name of ["pointerup", "pointercancel"]) canvas.addEventListener(name, () => { sky.held = false; });
  canvas.addEventListener("keydown", (event) => {
    const way = { ArrowLeft: [30, 0], ArrowRight: [-30, 0], ArrowUp: [0, 30], ArrowDown: [0, -30] }[event.key];
    if (!way) return;
    event.preventDefault();
    move(...way);
  });

  const draw = (passed) => {
    if (!STILL.matches) time += passed;
    if (!sky.held) {
      const slow = Math.exp(-passed * 2.5);
      for (const i of [0, 1]) {
        if (!STILL.matches) sky.turn[i] += sky.speed[i] * passed;
        sky.speed[i] *= slow;
      }
    } else sky.speed = sky.speed.map((v) => v * 0.8);
    sky.turn[1] = Math.min(Math.max(sky.turn[1], -0.9), 1.2);
    fit(canvas, 1.3e6);
    gl.viewport(0, 0, canvas.width, canvas.height);
    gl.useProgram(program);
    const aspect = canvas.clientWidth / canvas.clientHeight;
    gl.uniform1f(u.frameTimeCounter, time);
    gl.uniform2f(u.turn, ...sky.turn);
    gl.uniform3f(u.lens, aspect, 0.42 * (1 - sky.zoom * 0.72) * (aspect < 1 ? 1.5 : 1), aspect < 1 ? 0 : 0.28);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
    canvas.classList.add("ready");
  };
  draw(0);
  animate(canvas, draw);
  return sky;
}
