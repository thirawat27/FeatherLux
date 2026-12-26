// The page itself. Release data is read from GitHub in the visitor's browser, so publishing a release updates it.
import { Scene, STILL, openSky } from "./scene.js";
import { Rain, sound } from "./rain.js";

const REPO = "thirawat27/FeatherLux";
const RELEASES = `https://github.com/${REPO}/releases`;
const root = document.documentElement;
const $ = (id) => document.getElementById(id);
const say = (en, th) => (root.dataset.lang === "th" ? th : en);
const whole = (text) => text.replaceAll("เชดเดอร์", "เชด\u2060เด\u2060อร์"); // browsers would break this word at the end of a line
const make = (tag, text, options = {}) => Object.assign(document.createElement(tag), { textContent: whole(text) }, options);
const translated = []; // functions that write text again after the language changes

// ---------------------------------------------------------------- hour of the day
const HOURS = [ // light of the page, clock, darkness that a torch works against
  ["dawn", 6.3, 0.45, "Sunrise", "รุ่งเช้า"], ["dawn", 7.4, 0.1, "Morning", "เช้า"], ["day", 9.35, 0, "Late morning", "สาย"],
  ["day", 12, 0, "Noon", "เที่ยง"], ["day", 15.6, 0.05, "Afternoon", "บ่าย"], ["dusk", 17.3, 0.3, "Evening", "เย็น"],
  ["dusk", 17.75, 0.5, "Sunset", "ตะวันตกดิน"], ["night", 19.1, 1, "Nightfall", "หัวค่ำ"], ["night", 28.9, 1, "Before dawn", "ก่อนรุ่งสาง"],
];
const slider = $("hour"), sun = $("sun"), dial = $("dial"), play = $("play");
let hero = null, playing = false;

// The slider has noon in its middle, where the sun stands highest.
const toMoment = (place) => (place < 4 ? place * 0.75 : 3 + (place - 4) * 1.25);
const toPlace = (at) => (at < 3 ? at / 0.75 : 4 + (at - 3) / 1.25);
let moment = 0;        // hour in the list above; 8 to 9 leads from the last back to the first
let dialSize = [0, 0]; // measured only when the window changes, because asking makes the browser lay out the page

function showHour() {
  const low = Math.floor(moment), next = (low + 1) % 9, near = Math.round(moment) % 9;
  if (root.dataset.time !== HOURS[near][0]) root.dataset.time = HOURS[near][0];
  const from = HOURS[low][1], to = HOURS[next][1] + (next ? 0 : 24);
  const minutes = Math.round((from + (to - from) * (moment - low)) * 60) % 1440;
  const name = `${say(HOURS[near][3], HOURS[near][4])} ${String(Math.floor(minutes / 60)).padStart(2, "0")}:${String(minutes % 60).padStart(2, "0")}`;
  if ($("hour-name").textContent !== name) {
    $("hour-name").textContent = name;
    slider.setAttribute("aria-valuetext", name);
  }
  // On the way back to sunrise the sun fades out in the west and in again in the east.
  const back = Math.max(moment - 8, 0), x = back > 0.5 ? 0 : Math.min(toPlace(moment) / 8, 1);
  // Same curve as the path in the page: a quadratic from 19 over -17 back to 19, in 20 steps of height.
  const y = ((1 - x) ** 2 * 19 + 2 * x * (1 - x) * -17 + x * x * 19) / 20;
  sun.style.transform = `translate(${x * dialSize[0]}px, ${y * dialSize[1]}px)`;
  sun.style.opacity = back ? Math.abs(back * 2 - 1) : 1;
  if (root.classList.contains("no-gl")) {
    const picture = `showcase/hour-${near}.webp`;
    if ($("hero-plain").getAttribute("src") !== picture) $("hero-plain").src = picture;
  }
}

function measure() {
  dialSize = [dial.clientWidth - 34, dial.clientHeight - 27];
  showHour();
}

function setPlaying(on) {
  playing = on;
  play.setAttribute("aria-pressed", on);
  play.textContent = on ? say("Pause the day", "หยุดเวลา") : say("Let the day pass", "ปล่อยให้เวลาเดิน");
}

function localHour() {
  const now = new Date(), h = now.getHours() + now.getMinutes() / 60;
  const at = HOURS.findIndex((entry) => entry[1] > h);
  if (h < HOURS[0][1] || at < 0) return 8;
  return at - 1 + (h - HOURS[at - 1][1]) / (HOURS[at][1] - HOURS[at - 1][1]);
}

moment = localHour();
slider.value = toPlace(moment);
slider.addEventListener("input", () => { setPlaying(false); moment = toMoment(Number(slider.value)); showHour(); });
play.addEventListener("click", () => setPlaying(!playing));
addEventListener("resize", measure);
measure();
translated.push(showHour, () => setPlaying(playing));

// ---------------------------------------------------------------- the name, in blocks
const GLYPHS = {
  F: "##### #.... #.... ####. #.... #.... #....", e: "..... ..... .###. #...# ##### #.... .###.", a: "..... ..... .###. ....# .#### #...# .####",
  t: ".#.. .#.. #### .#.. .#.. .#.. ..##", h: "#.... #.... #.##. ##..# #...# #...# #...#", r: "..... ..... #.##. ##..# #.... #.... #....",
  L: "#.... #.... #.... #.... #.... #.... #####", u: "..... ..... #...# #...# #...# #..## .##.#", x: "..... ..... #...# .#.#. ..#.. .#.#. #...#",
};
// Every block also fills the place to its right, which makes the upright strokes two blocks wide.
const spell = (word) => Array.from({ length: 7 }, (_, row) => [...word].map((c) => GLYPHS[c].split(" ")[row] + ".").join(".").replace(/#(?=\.)/g, "##").replace(/##\./g, "##"));

function placeName(scene) {
  const { clientWidth: w, clientHeight: h } = scene.canvas;
  let rows = spell("FeatherLux"), share = 0.83, left = 0.045;
  if (w / h < 0.9) { // tall screens: two lines
    const first = spell("Feather"), second = spell("Lux").map((row) => row.padEnd(first[0].length, "."));
    rows = [...first, ".".repeat(first[0].length), ...second];
  }
  const tall = Math.min(share * w / rows[0].length * rows.length / h, 0.46), wide = tall * h / rows.length * rows[0].length / w;
  scene.setLetters({ rows, box: [rows.length > 7 ? (1 - wide) / 2 : left, 1 - 84 / h - tall, wide, tall] });
}

// ---------------------------------------------------------------- scenes
const picture = (name, dark, focus = 0, relief = name) => ({ picture: `showcase/${name}.webp`, relief: `showcase/${relief}.relief.webp`, dark, focus });
const STOPS = [["Forest", 71, 0.15], ["Badlands", 78, 0.05], ["Snowy Taiga", 74, 0.75], ["Deep caves", -52, 1], ["Crimson Forest", 46, 0.3], ["Warped Forest", 52, 0.35], ["The End", 64, 0.25]];

function plain(problem) {
  if (problem) console.warn("Showing still pictures:", problem);
  hero = null;
  root.classList.add("no-gl");
  for (const sign of document.querySelectorAll(".waiting")) sign.classList.remove("waiting");
  showHour();
}

function openScenes() {
  hero = new Scene($("hero-canvas"), HOURS.map((h, i) => picture(`hour-${i}`, h[2], 0.12, "hours")), { samePlace: true });
  hero.onlost = plain;
  hero.position = moment;
  // Warm white against the sky, a little darker by night so that it does not glare.
  const tints = { dawn: [1, 0.86, 0.74], day: [1, 0.98, 0.94], dusk: [1, 0.80, 0.66], night: [0.42, 0.62, 0.70] };
  hero.letterTint = tints[root.dataset.time];
  hero.before = (passed) => {
    if (playing) {
      moment = (moment + passed * 0.3) % 9;
      slider.value = Math.min(toPlace(moment), 8);
      showHour();
      hero.position = moment;
    } else hero.position += (moment - hero.position) * (1 - Math.exp(-passed * 7)); // light glides after the hand
    const goal = tints[root.dataset.time];
    hero.letterTint = hero.letterTint.map((v, i) => v + (goal[i] - v) * Math.min(passed * 3, 1));
  };
  placeName(hero);
  addEventListener("resize", () => placeName(hero));
  hero.start();
  const light = navigator.connection?.saveData;

  const names = ["forest", "canyon", "snow", "ores", "crimson", "warped", "end"], focus = [0, 0.1, 0, -0.05, 0.02, 0.05, 0.02];
  const journey = new Scene($("journey-canvas"), names.map((n, i) => picture(n, STOPS[i][2], focus[i])));
  journey.onlost = plain;
  const stops = [...document.querySelectorAll(".stops article")], coords = $("coords");
  let depth = STOPS[0][1];
  journey.before = (passed) => {
    const middle = innerHeight / 2;
    const at = stops.reduce((sum, stop) => {
      const box = stop.getBoundingClientRect();
      return sum + Math.min(Math.max((middle - (box.top + box.height / 2)) / box.height, 0), 1);
    }, 0);
    const whole = Math.min(Math.floor(at), stops.length - 1), part = Math.min(Math.max((at - whole - 0.28) / 0.44, 0), 1);
    // Follow the scroll softly: a mouse wheel moves the page in steps.
    const goal = Math.min(whole + part, stops.length - 1);
    journey.position = STILL.matches || Math.abs(goal - journey.position) > 1.5 ? goal : journey.position + (goal - journey.position) * (1 - Math.exp(-passed * 6));
    if (Math.abs(goal - journey.position) < 0.002) journey.position = goal;
    const here = STOPS[Math.round(journey.position)];
    depth = STILL.matches ? here[1] : depth + (here[1] - depth) * Math.min(passed * 5, 1);
    const text = `Y ${Math.round(depth)}\n${here[0]}`;
    if (coords.textContent !== text) coords.textContent = text;
  };
  journey.start();
  if (!light) hero.warm().then(() => journey.warm());

  // Each text comes in when it reaches the middle of the screen.
  const seen = new IntersectionObserver((entries) => entries.forEach((e) => e.target.classList.toggle("seen", e.isIntersecting)), { rootMargin: "-22% 0px -22% 0px" });
  for (const sign of document.querySelectorAll(".stops .sign")) {
    sign.classList.add("waiting");
    seen.observe(sign);
  }

  openSky($("hole-canvas")).then((sky) => {
    $("zoom").addEventListener("input", (event) => { sky.zoom = Number(event.target.value); });
  }).catch((problem) => {
    console.warn("End sky:", problem);
    $("hole").remove();
  });
}

// The bar is clear above scenes, and solid where text passes under it.
function watchBar() {
  const scenes = [...document.querySelectorAll(".scene")];
  const look = () => $("bar").classList.toggle("over", scenes.some((s) => { const b = s.getBoundingClientRect(); return b.top <= 32 && b.bottom > (s.id === "journey" ? 48 : innerHeight * 0.6) && (s.id !== "effects" || b.top > -40); }));
  addEventListener("scroll", look, { passive: true });
  look();
}

// ---------------------------------------------------------------- effects
const TOPICS = [
  ["Light and shadow", "แสงและเงา", "canyon", "Soft shadows from the sun, the moon and the black hole of the End. Shade keeps its blue-green colour and never drops to black.", "เงานุ่มจากดวงอาทิตย์ ดวงจันทร์ และหลุมดำใน The End ส่วนในร่มยังเป็นสีฟ้าอมเขียว ไม่ดำทึบ",
    ["Shadows", "Shadow Distance", "Shadow Softness", "Stained Glass Light", "Corner Shade"], ["เงา", "ระยะเงา", "ความนุ่มของเงา", "แสงผ่านกระจกสี", "เงามุม"]],
  ["Sky", "ท้องฟ้า", "moonlake", "A big moon that follows the phases of the game, stars that turn with the night, and three kinds of clouds: flat, volumetric or blocky.", "ดวงจันทร์ใหญ่ที่ข้างขึ้นข้างแรมตรงกับเกม ดาวที่หมุนไปตามคืน และเมฆสามแบบ คือ แบน มีมิติ หรือเป็นบล็อก",
    ["Clouds", "Cloud Amount", "Cloud Shadows", "Aurora", "Black Hole"], ["เมฆ", "ปริมาณเมฆ", "เงาเมฆ", "แสงเหนือ", "หลุมดำ"]],
  ["Air", "อากาศ", "forest", "Mist gathers in the valleys at dawn and shafts of light fall through gaps. The Nether and the End have air of their own.", "หมอกลงในหุบเขาตอนเช้า ลำแสงส่องผ่านช่องว่าง ส่วน Nether และ The End มีอากาศเป็นของตัวเอง",
    ["Light Shafts", "Light Shaft Strength", "Mist"], ["ลำแสง", "ความแรงของลำแสง", "หมอก"]],
  ["Water", "น้ำ", "cherry", "Clear and teal near the shore, darker as it gets deeper. It bends what lies below, mirrors what stands above and throws moving light on the bed.", "ใสและเขียวน้ำทะเลใกล้ฝั่ง เข้มขึ้นตามความลึก หักเหภาพใต้น้ำ สะท้อนสิ่งที่อยู่เหนือน้ำ และทอดลายแสงลงบนพื้น",
    ["Waves", "Wave Strength", "Refraction", "Caustics", "Reflections"], ["คลื่น", "ความแรงของคลื่น", "การหักเห", "ลายแสงใต้น้ำ", "เงาสะท้อน"]],
  ["Wind", "ลม", "coast", "One wind moves everything: leaves, grass, waves, clouds and rain all lean the same way, in the same gusts.", "ลมเดียวขยับทุกอย่าง ใบไม้ หญ้า คลื่น เมฆ และฝน เอนไปทางเดียวกันในจังหวะเดียวกัน",
    ["Waving Plants", "Waving Leaves", "Wind Strength", "Wind Speed"], ["หญ้าพลิ้ว", "ใบไม้พลิ้ว", "ความแรงลม", "ความเร็วลม"]],
  ["Lamps and ores", "โคมไฟและแร่", "village", "Torches and lamps give warm amber light. Ores, fungi and lamps throw their own colour on the blocks next to them.", "คบเพลิงและโคมให้แสงสีอำพันอุ่นๆ ส่วนแร่ เห็ดยักษ์ และโคม สาดสีของตัวเองใส่บล็อกข้างๆ",
    ["Glowing Ores", "Coloured Glow", "Glow Strength", "Torch Light"], ["แร่เรืองแสง", "แสงสีรอบข้าง", "ความแรงของแสงเรือง", "แสงคบเพลิง"]],
  ["Rain", "ฝน", "village-rain", "Short, soft drops lean with the wind and leave rings where they land. The ground turns wet and puddles pick up the light of the windows.", "เม็ดฝนสั้นๆ นุ่มตา เอนไปตามลม และทิ้งวงน้ำไว้ตรงที่ตก พื้นเปียก และแอ่งน้ำสะท้อนแสงจากหน้าต่าง",
    ["Rain Drops", "Rain Amount", "Rain Splashes", "Rain Puddles"], ["เม็ดฝน", "ปริมาณฝน", "วงน้ำกระเซ็น", "แอ่งน้ำฝน"]],
  ["Storm", "พายุ", "storm", "Every strike of the game lights the clouds and the whole land, and bolts flash on the horizon until the storm moves on.", "ฟ้าผ่าทุกครั้งในเกมทำให้เมฆและแผ่นดินสว่างวาบ และมีสายฟ้าที่ขอบฟ้าไปจนกว่าพายุจะผ่าน",
    ["Lightning", "Rain Amount", "Wind Strength"], ["ฟ้าผ่า", "ปริมาณฝน", "ความแรงลม"]],
  ["Under water", "ใต้น้ำ", "underwater", "Blue-green depth with light dancing over the sand, and a clear way back up.", "ความลึกสีฟ้าอมเขียว มีลายแสงเต้นอยู่บนพื้นทราย และยังมองเห็นผิวน้ำด้านบน",
    ["Caustics", "Refraction"], ["ลายแสงใต้น้ำ", "การหักเห"]],
];

// Topics that move: the view without drops, and the same view in the light of a strike.
const LIVE = { "village-rain": ["rain-air"], storm: ["storm-air", "storm-flash"] };

function buildTopics() {
  const list = $("topics"), frame = $("topic-pictures");
  let chosen = 0, started = false, rain = null;
  const listen = $("listen");
  listen.addEventListener("click", () => {
    if (sound.on) sound.stop();
    else sound.start();
    write();
  });
  const buttons = TOPICS.map((_, i) => {
    const button = make("button", "", { type: "button", id: `topic-${i}` });
    button.setAttribute("role", "tab");
    button.setAttribute("aria-controls", "topic");
    button.addEventListener("click", () => choose(i));
    list.append(button);
    return button;
  });
  function write() {
    TOPICS.forEach((topic, i) => {
      buttons[i].textContent = say(topic[0], topic[1]);
      buttons[i].setAttribute("aria-selected", i === chosen);
      buttons[i].tabIndex = i === chosen ? 0 : -1;
    });
    const topic = TOPICS[chosen];
    $("topic").setAttribute("aria-labelledby", `topic-${chosen}`);
    $("topic-text").textContent = say(topic[3], topic[4]);
    $("topic-options").replaceChildren(...say(topic[5], topic[6]).map((name) => make("li", name)));
    listen.hidden = STILL.matches || !LIVE[topic[2]];
    listen.setAttribute("aria-pressed", sound.on);
    listen.textContent = sound.on ? say("Turn the sound off", "ปิดเสียง") : say("Turn the sound on", "เปิดเสียง");
  }
  function choose(i) {
    const first = started === false;
    if (i === chosen && !first) return;
    started = true;
    chosen = i;
    const live = !STILL.matches && LIVE[TOPICS[i][2]];
    const images = (live || [TOPICS[i][2]]).map((name) => Object.assign(new Image(1600, 900), { alt: "", decoding: "async", loading: first ? "lazy" : "eager", src: `showcase/${name}.webp` }));
    const view = make("div", "", { className: first ? "view" : "view new" });
    view.append(...images);
    if (images[1]) images[1].style.opacity = 0;
    if (!live) sound.stop();
    // Fade in only once the pictures can be shown.
    (first ? Promise.resolve() : Promise.all(images.map((image) => image.decode().catch(() => {})))).then(() => {
      if (chosen !== i) return;
      rain?.stop();
      rain = null;
      frame.append(view);
      while (frame.children.length > 2) frame.firstChild.remove();
      if (live) rain = new Rain(view, images[1] ?? null);
    });
    write();
  }
  list.addEventListener("keydown", (event) => {
    const step = { ArrowDown: 1, ArrowRight: 1, ArrowUp: -1, ArrowLeft: -1 }[event.key];
    if (!step) return;
    event.preventDefault();
    choose((chosen + step + TOPICS.length) % TOPICS.length);
    buttons[chosen].focus();
  });
  choose(0);
  translated.push(write);
}

// ---------------------------------------------------------------- profiles
const PROFILES = [
  ["Potato", "For very old computers. New colours and light, no shadows.", "สำหรับเครื่องเก่ามาก ได้สีและแสงใหม่ แต่ไม่มีเงา"],
  ["Low", "For older laptops. Adds shadows, clear water and flat clouds.", "สำหรับโน้ตบุ๊กรุ่นเก่า เพิ่มเงา น้ำใส และเมฆแบบแบน"],
  ["Medium", "For recent built-in graphics. Nearly every effect, at low detail.", "สำหรับการ์ดจอในตัวรุ่นใหม่ ได้เอฟเฟกต์เกือบครบในความละเอียดต่ำ"],
  ["High", "The default, for gaming graphics cards.", "ค่าเริ่มต้น สำหรับการ์ดจอเกม"],
  ["Ultra", "For strong gaming cards. Longer shadows, finer clouds and shafts.", "สำหรับการ์ดจอเกมแรงๆ เงาไกลขึ้น เมฆและลำแสงละเอียดขึ้น"],
];

function buildProfiles() {
  for (const [side, start] of [["left", 0], ["right", 4]]) {
    const box = $(`${side}-side`), image = $(`${side}-picture`), options = make("div", "", { className: "options" }), text = make("p", "");
    let chosen = start;
    const write = () => {
      text.textContent = say(PROFILES[chosen][1], PROFILES[chosen][2]);
      image.alt = say(`Cherry grove with the ${PROFILES[chosen][0]} profile`, `ป่าซากุระในโปรไฟล์ ${PROFILES[chosen][0]}`);
    };
    PROFILES.forEach(([name], i) => {
      const label = make("label", ""), input = make("input", "", { type: "radio", name: `${side}-profile`, value: i, checked: i === start });
      input.addEventListener("change", () => {
        chosen = i;
        image.src = `showcase/profile-${name.toLowerCase()}.webp`;
        write();
      });
      label.append(input, make("span", name));
      options.append(label);
    });
    box.append(options, text);
    write();
    translated.push(write);
  }
  $("split").addEventListener("input", (event) => $("compare").style.setProperty("--split", `${event.target.value}%`));
}

// ---------------------------------------------------------------- releases
let releases = null; // null = not known yet, "failed", or a list
const list = () => (Array.isArray(releases) ? releases : []);
const megabytes = (bytes) => `${new Intl.NumberFormat("en", { maximumFractionDigits: 1 }).format(bytes / 1048576)} MB`;
// Thai dates use the Buddhist year, which is what the th-TH calendar gives.
const day = (text) => new Date(text).toLocaleDateString(say("en-GB", "th-TH"), { day: "numeric", month: "long", year: "numeric" });

function showStatus() {
  const newest = list()[0];
  $("release-status").textContent = releases === null ? say("Looking up the latest version", "กำลังดูรุ่นล่าสุด")
    : releases === "failed" ? say("GitHub did not answer. The button below goes straight to the latest file.", "ติดต่อ GitHub ไม่ได้ในตอนนี้ ปุ่มด้านล่างจะพาไปที่ไฟล์ล่าสุดโดยตรง")
    : !newest ? say("The first version is not out yet. Its files will appear here as soon as it is.", "ยังไม่ได้ปล่อยรุ่นแรก ไฟล์จะขึ้นที่นี่ทันทีเมื่อปล่อย")
    : say(`Latest version: ${newest.tag_name}, released ${day(newest.published_at)}`, `รุ่นล่าสุด ${newest.tag_name} ปล่อยเมื่อ ${day(newest.published_at)}`);
}

// Release notes are plain text to this page: headings, bullets and paragraphs, never HTML.
function writeNotes(parent, text) {
  let bullets = null;
  for (const line of text.split(/\r?\n/)) {
    const plainLine = line.replace(/\*\*|`/g, "").replace(/\[([^\]]+)\]\([^)]*\)/g, "$1").trim();
    const kind = /^#+\s/.test(plainLine) ? "h4" : /^[-*]\s/.test(plainLine) ? "li" : plainLine ? "p" : "";
    if (kind !== "li") bullets = null;
    if (!kind) continue;
    const item = make(kind, plainLine.replace(/^(#+|[-*])\s+/, ""));
    if (kind === "li") {
      if (!bullets) parent.append((bullets = make("ul", "")));
      bullets.append(item);
    } else parent.append(item);
  }
}

function showNotes() {
  const box = $("notes");
  if (!list().length) {
    box.replaceChildren(make("p", releases === null ? "" : releases === "failed" ? say("The release notes could not be loaded. You can read them on GitHub.", "โหลดบันทึกการเปลี่ยนแปลงไม่ได้ อ่านได้ที่ GitHub")
      : say("Release notes appear here once the first version is out.", "บันทึกการเปลี่ยนแปลงจะขึ้นที่นี่เมื่อปล่อยรุ่นแรก")));
    return;
  }
  box.replaceChildren(...list().slice(0, 5).map((release) => {
    const article = make("article", "", { className: "release" });
    article.append(make("h3", release.name || release.tag_name), make("time", day(release.published_at), { dateTime: release.published_at }));
    writeNotes(article, release.body || "");
    return article;
  }));
}

async function loadReleases() {
  try {
    const answer = await fetch(`https://api.github.com/repos/${REPO}/releases?per_page=20`, { headers: { Accept: "application/vnd.github+json" } });
    if (!answer.ok) throw new Error(`GitHub answered ${answer.status}`);
    releases = (await answer.json()).filter((r) => !r.draft && !r.prerelease);
  } catch (problem) {
    console.warn("Release list:", problem);
    releases = "failed";
  }
  showStatus();
  showNotes();
  showTicket();
}

// ---------------------------------------------------------------- download
// OptiFine's edition for each game version, null where it has none. Iris covers all of them. See docs/COMPATIBILITY.md.
const VERSIONS = [
  ["26.4.1", null], ["26.4", null], ["26.3", "HD U K3"], ["26.2", "HD U K2 pre5"], ["26.1.2", "HD U K1 pre2"], ["26.1.1", null], ["26.1", null],
  ["1.21.11", "HD U J9"], ["1.21.10", "HD U J7 pre11"], ["1.21.9", "HD U J7 pre2"], ["1.21.8", "HD U J6 pre16"], ["1.21.7", "HD U J6 pre7"],
  ["1.21.6", "HD U J6 pre3"], ["1.21.5", null], ["1.21.4", "HD U J3"], ["1.21.3", "HD U J2"], ["1.21.2", null], ["1.21.1", "HD U J1"], ["1.21", "HD U J1 pre9"],
];
const GRAPHICS_API = new Set(["26.4.1", "26.4", "26.3", "26.2"]); // versions with the Graphics API setting

// Text with [links](address) and `file names`, written without HTML.
function rich(text) {
  const parts = document.createDocumentFragment();
  for (const piece of text.split(/(\[[^\]]+\]\([^)]+\)|`[^`]+`)/)) {
    const link = piece.match(/^\[([^\]]+)\]\(([^)]+)\)$/);
    parts.append(link ? make("a", link[1], { href: link[2] }) : piece.startsWith("`") ? make("code", piece.slice(1, -1)) : whole(piece));
  }
  return parts;
}

function showTicket() {
  const form = $("choices"), java = form.elements.edition.value === "java", optifine = java && form.elements.loader.value === "optifine";
  const version = form.elements.version.value, edition = VERSIONS.find(([v]) => v === version)[1];
  form.dataset.edition = form.elements.edition.value;
  const file = java ? "FeatherLux-Java.zip" : "FeatherLux-Bedrock.mcpack";
  let title, note, steps;
  if (!java) {
    title = "Bedrock";
    note = say("Needs Minecraft 1.21.120 or later on a device that can run Vibrant Visuals.", "ต้องใช้ Minecraft 1.21.120 ขึ้นไป บนเครื่องที่เปิด Vibrant Visuals ได้");
    steps = [say("Open `FeatherLux-Bedrock.mcpack`. The game imports it.", "เปิดไฟล์ `FeatherLux-Bedrock.mcpack` เกมจะนำเข้าให้เอง"),
      say("Go to Settings › Global Resources and activate FeatherLux.", "ไปที่ Settings › Global Resources แล้วเปิดใช้ FeatherLux"),
      say("Go to Settings › Video and choose Vibrant Visuals.", "ไปที่ Settings › Video แล้วเลือก Vibrant Visuals")];
  } else if (optifine && !edition) {
    title = say(`No OptiFine for ${version}`, `ไม่มี OptiFine สำหรับ ${version}`);
    note = say("OptiFine never came out for this version. Choose Iris instead; it uses the same FeatherLux file.", "OptiFine ไม่ได้ออกสำหรับรุ่นนี้ ให้เลือก Iris แทน ใช้ไฟล์ FeatherLux ไฟล์เดียวกัน");
    steps = [];
  } else {
    title = `${optifine ? `OptiFine ${edition}` : "Iris"}, Minecraft ${version}`;
    note = optifine && edition.includes("pre") ? say("For this version OptiFine only has a preview edition. If it gives you trouble, try Iris.", "รุ่นนี้ OptiFine มีเฉพาะรุ่นทดลอง ถ้ามีปัญหาให้ลองใช้ Iris")
      : optifine ? "" : say("Runs on Fabric or NeoForge, and on Quilt up to 1.21.11.", "ใช้ได้กับ Fabric หรือ NeoForge และ Quilt ถึงรุ่น 1.21.11");
    steps = [optifine ? say(`Install [OptiFine ${edition}](https://optifine.net/downloads) for Minecraft ${version}.`, `ติดตั้ง [OptiFine ${edition}](https://optifine.net/downloads) สำหรับ Minecraft ${version}`)
      : say(`Install [Iris](https://www.irisshaders.dev/download) for Minecraft ${version}, together with Sodium.`, `ติดตั้ง [Iris](https://www.irisshaders.dev/download) สำหรับ Minecraft ${version} พร้อม Sodium`)];
    if (GRAPHICS_API.has(version)) steps.push(say("In Options › Video Settings set Graphics API to Prefer OpenGL and restart the game.", "ที่ Options › Video Settings ตั้ง Graphics API เป็น Prefer OpenGL แล้วเปิดเกมใหม่"));
    steps.push(optifine ? say("Open Options › Video Settings › Shaders and press Shaders Folder.", "เปิด Options › Video Settings › Shaders แล้วกด Shaders Folder")
      : say("Open Options › Video Settings › Shader Packs and press Open Shader Pack Folder.", "เปิด Options › Video Settings › Shader Packs แล้วกด Open Shader Pack Folder"),
      say("Put `FeatherLux-Java.zip` in that folder. Do not unpack it.", "วาง `FeatherLux-Java.zip` ในโฟลเดอร์นั้น ไม่ต้องแตกไฟล์"),
      say("Choose FeatherLux in the list, then pick a profile in the shader options.", "เลือก FeatherLux ในรายการ แล้วเลือกโปรไฟล์ในตัวเลือกของเชดเดอร์"));
  }
  $("ticket-title").textContent = title;
  $("ticket-note").textContent = note;
  $("ticket-steps").replaceChildren(...steps.map((step) => {
    const item = make("li", "");
    item.append(rich(step));
    return item;
  }));

  // The newest release that carries this file; one edition may be updated without the other.
  const release = list().find((r) => r.assets.some((a) => a.name === file)), asset = release?.assets.find((a) => a.name === file);
  const button = $("ticket-button"), usable = steps.length > 0;
  button.hidden = !usable || (!asset && releases !== "failed");
  button.textContent = say("Download ", "ดาวน์โหลด ") + (java ? "Java" : "Bedrock");
  button.href = asset ? asset.browser_download_url : `${RELEASES}/latest/download/${file}`;
  $("ticket-file").textContent = !usable || releases === null ? "" : asset ? `${file}, ${release.tag_name}, ${megabytes(asset.size)}`
    : releases === "failed" ? file : say("No file to download yet.", "ยังไม่มีไฟล์ให้ดาวน์โหลด");
}

// ---------------------------------------------------------------- language
function setLanguage(code) {
  root.dataset.lang = root.lang = code;
  const button = $("language");
  button.textContent = code === "en" ? "ไทย" : "EN";
  button.lang = code === "en" ? "th" : "en";
  button.setAttribute("aria-label", code === "en" ? "เปลี่ยนเป็นภาษาไทย" : "Switch to English");
  for (const input of document.querySelectorAll("[data-th]")) {
    input.dataset.en ??= input.getAttribute("aria-label");
    input.setAttribute("aria-label", input.dataset[code]);
  }
  for (const write of translated) write();
}
$("language").addEventListener("click", () => {
  const code = root.dataset.lang === "en" ? "th" : "en";
  try { localStorage.setItem("language", code); } catch { /* private mode */ }
  setLanguage(code);
});

// ---------------------------------------------------------------- start
$("version").append(...VERSIONS.map(([v]) => make("option", v, { value: v })));
$("choices").addEventListener("input", showTicket);
$("choices").addEventListener("submit", (event) => event.preventDefault());
translated.push(showStatus, showNotes, showTicket);
buildTopics();
buildProfiles();
watchBar();
let saved = null;
try { saved = localStorage.getItem("language"); } catch { /* private mode */ }
setLanguage(saved === "th" ? "th" : "en");
try { openScenes(); } catch (problem) { plain(problem); }
loadReleases();
