// Falling rain, lightning and (only when asked for) the sound of a storm, over a still picture.
// The drops have the shape of the pack's own: short, blocky sticks that lean with the wind.
const LEAN = 0.17;          // sideways way per way down
const PAUSE = [5, 9];       // seconds between two strikes, always far apart
const between = ([low, high]) => low + Math.random() * (high - low);

export class Rain {
  // flash = picture of the same view in the light of a strike, or null for rain without lightning
  constructor(box, flash) {
    this.box = box;
    this.flash = flash;
    this.canvas = document.createElement("canvas");
    this.canvas.setAttribute("aria-hidden", "true");
    box.append(this.canvas);
    this.pen = this.canvas.getContext("2d");
    this.drops = [];
    this.rings = [];
    this.last = 0;
    this.strike = 0;
    this.next = 1.6;
    this.seen = false;
    this.sizes = new ResizeObserver(() => this.resize());
    this.sizes.observe(box);
    this.watch = new IntersectionObserver(([entry]) => {
      this.seen = entry.isIntersecting;
      this.last = 0;
      if (this.seen) this.run();
      sound.hush(!this.seen);
    });
    this.watch.observe(box);
  }

  resize() {
    const wide = this.box.clientWidth, tall = this.box.clientHeight;
    if (!wide || !tall) return;
    this.canvas.width = wide;
    this.canvas.height = tall;
    const count = Math.min(190, Math.round(wide * tall / 7000));
    this.drops = Array.from({ length: count }, () => this.drop({}, Math.random() * tall));
  }

  drop(drop, y) {
    const near = Math.random() ** 2.4, tall = this.canvas.height; // most drops are far away
    const size = tall / 900;
    return Object.assign(drop, {
      x: Math.random() * (this.canvas.width + tall * LEAN) - tall * LEAN * 0.5, y,
      long: (12 + 46 * near) * size * (0.6 + Math.random() * 0.4), wide: 1 + 3.4 * near * size,
      fast: tall * (0.95 + 1.0 * near), light: 0.13 + 0.17 * Math.random(),
    });
  }

  run() {
    if (this.running) return;
    this.running = true;
    const step = (now) => {
      if (!this.seen || !this.box.isConnected) {
        this.running = false;
        return;
      }
      this.draw(Math.min((now - (this.last || now)) / 1000, 0.05));
      this.last = now;
      requestAnimationFrame(step);
    };
    requestAnimationFrame(step);
  }

  draw(time) {
    const { pen, canvas } = this, tall = canvas.height;
    pen.setTransform(1, 0, 0, 1, 0, 0);
    pen.clearRect(0, 0, canvas.width, tall);
    // Rings on the ground, in the lowest part of the picture.
    if (this.rings.length < 26 && Math.random() < time * 34) {
      const y = 0.70 + 0.30 * Math.random();
      this.rings.push({ x: Math.random() * canvas.width, y: y * tall, size: (y - 0.55) * tall * 0.05, age: 0 });
    }
    this.rings = this.rings.filter((ring) => (ring.age += time * 2.6) < 1);
    pen.lineWidth = 1;
    for (const ring of this.rings) {
      pen.strokeStyle = `rgb(222 230 244 / ${0.30 * (1 - ring.age)})`;
      pen.beginPath();
      pen.ellipse(ring.x, ring.y, ring.size * (0.2 + ring.age), ring.size * (0.2 + ring.age) * 0.34, 0, 0, 7);
      pen.stroke();
    }
    pen.setTransform(1, 0, LEAN, 1, 0, 0); // the whole sheet leans
    for (const drop of this.drops) {
      drop.y += drop.fast * time;
      if (drop.y > tall) this.drop(drop, -80);
      pen.fillStyle = `rgb(214 222 238 / ${drop.light})`;
      pen.fillRect(drop.x - LEAN * tall * 0.5, drop.y, drop.wide, drop.long);
    }
    if (this.flash) this.lightning(time);
  }

  lightning(time) {
    this.next -= time;
    if (this.next <= 0) {
      this.next = between(PAUSE);
      this.strike = 0.0001;
      sound.thunder(0.7 + Math.random());
    }
    if (!this.strike) return;
    this.strike += time;
    const age = this.strike;
    // Two strokes down the same path, then the light dies away.
    const light = Math.exp(-age * 7) + (age > 0.17 ? 0.75 * Math.exp(-(age - 0.17) * 4) : 0);
    this.flash.style.opacity = Math.min(light, 1);
    if (age > 1.8) {
      this.strike = 0;
      this.flash.style.opacity = 0;
    }
  }

  stop() {
    this.seen = false;
    this.sizes.disconnect();
    this.watch.disconnect();
  }
}

// Rain and thunder made from noise in the browser. Silent until the visitor switches it on.
export const sound = {
  on: false,
  start() {
    this.on = true;
    if (!this.air) {
      this.air = new AudioContext();
      const noise = this.air.createBuffer(1, this.air.sampleRate * 4, this.air.sampleRate), data = noise.getChannelData(0);
      for (let i = 0; i < data.length; i++) data[i] = Math.random() * 2 - 1;
      this.noise = noise;
      this.out = this.air.createGain();
      this.out.gain.value = 0;
      this.out.connect(this.air.destination);
      const rain = this.air.createGain();
      rain.gain.value = 0.045;
      this.hiss("highpass", 700).connect(this.tune("lowpass", 5200)).connect(rain).connect(this.out);
    }
    this.air.resume();
    this.hush(false);
  },
  stop() {
    this.on = false;
    this.hush(true);
  },
  hush(quiet) {
    if (this.air) this.out.gain.setTargetAtTime(this.on && !quiet ? 1 : 0, this.air.currentTime, 0.25);
  },
  tune(type, frequency) {
    const filter = this.air.createBiquadFilter();
    filter.type = type;
    filter.frequency.value = frequency;
    return filter;
  },
  hiss(type, frequency) {
    const source = this.air.createBufferSource(), filter = this.tune(type, frequency);
    source.buffer = this.noise;
    source.loop = true;
    source.connect(filter);
    source.start(0, Math.random() * 3);
    return filter;
  },
  // Light arrives first, the thunder rolls in after it.
  thunder(delay) {
    if (!this.on || !this.air) return;
    const start = this.air.currentTime + delay, source = this.air.createBufferSource();
    const deep = this.tune("lowpass", 700), volume = this.air.createGain();
    source.buffer = this.noise;
    source.loop = true;
    deep.frequency.setValueAtTime(700, start);
    deep.frequency.exponentialRampToValueAtTime(70, start + 2.8);
    volume.gain.setValueAtTime(0, start);
    volume.gain.linearRampToValueAtTime(0.55, start + 0.06);
    for (let i = 1; i < 7; i++) volume.gain.linearRampToValueAtTime((0.55 - i * 0.075) * (0.45 + Math.random() * 0.55), start + i * 0.5);
    volume.gain.linearRampToValueAtTime(0, start + 4.2);
    source.connect(deep).connect(volume).connect(this.out);
    source.start(start, Math.random() * 3);
    source.stop(start + 4.3);
  },
};
