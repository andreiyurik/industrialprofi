import { decimal, k, locale, publish } from "./shell.mjs";

const T = {
  ru: {
    title: "Как датчик превращает воду в ток",
    hint: "Потяни воду вверх или вниз",
    label:
      "Разрез гидростатического датчика уровня LT1 насосной станции. Вода из резервуара по патрубку доходит до мембраны и давит на неё. Чем выше уровень, тем сильнее давление и прогиб мембраны. Электроника в круглом корпусе превращает прогиб в ток 4–20 мА, который уходит по двум проводам: пустой резервуар — 4 мА, 3 метра — 20 мА.",
    stage: "Уровень воды в резервуаре",
    membrane: "мембрана",
    gauges: "тензодатчики",
    tank: "резервуар",
    cabinet: "в шкаф",
    level: "уровень",
    metre: "м",
    ma: "мА",
  },
  en: {
    title: "How the sensor turns water into current",
    hint: "Drag the water up or down",
    label:
      "Cutaway of the hydrostatic level transmitter LT1 of a pump station. Water from the tank reaches the membrane through a nozzle and presses on it. The higher the level, the stronger the pressure and the bend. The electronics in the round housing turn the bend into a 4–20 mA current leaving on two wires: empty tank is 4 mA, 3 metres is 20 mA.",
    stage: "Water level in the tank",
    membrane: "membrane",
    gauges: "strain gauges",
    tank: "tank",
    cabinet: "to cabinet",
    level: "level",
    metre: "m",
    ma: "mA",
  },
}[locale];

const WIDTH = 480;
const HEIGHT = 390;

const Z0 = 30;
const ZS = 42;
const FLOOR = 23;
const TOP = Z0 + ZS * 3 + 12;
const BULGE = 14;
const MEM_X = 8;
const MEM_LO = 7;
const MEM_HI = 53;
const START = 1.5;

const P = k.fitProjection(
  [[-146, 0, Z0], [-116, 0, TOP], [-116, -30, TOP], [116, 0, 101], [8, 0, -24], [22, 0, 146], [-116, 0, 4]],
  WIDTH,
  HEIGHT,
  { pad: 8, azimuth: 70, elevation: 18 },
);

const at = (x, y, z) => k.iso([x, y, z], P);
const poly = (points, closed = true) => k.pathOf(points.map((p) => at(...p)), closed);
const xz = (points, y = 0, closed = true) => poly(points.map(([x, z]) => [x, y, z]), closed);
const shape = (d, cls) => `<path class="${cls}" d="${d}"/>`;
const line = (d, tone = "lo", cls) => k.lineSvg(d, { tone, className: cls });
const rect = (x0, x1, z0, z1) => [[x0, z0], [x1, z0], [x1, z1], [x0, z1]];
const circle = (cu, cv, r, from = 0, to = 360, steps = 40) =>
  Array.from({ length: steps + 1 }, (_, i) => {
    const a = ((from + ((to - from) * i) / steps) * Math.PI) / 180;
    return [cu + r * Math.cos(a), cv + r * Math.sin(a)];
  }).slice(0, to - from >= 360 ? steps : steps + 1);

const rad = Math.PI / 180;
const VIEW = [Math.cos(P.azimuth * rad) * Math.cos(P.elevation * rad), Math.sin(P.azimuth * rad) * Math.cos(P.elevation * rad), Math.sin(P.elevation * rad)];
const LIGHT = [-Math.sin(P.azimuth * rad), Math.cos(P.azimuth * rad)];

const dot3 = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];

function prism(profile, axis, from, to, { tone = "mid", lit = false, seam = true } = {}) {
  const point = ([u, v], a) => (axis === "x" ? [a, u, v] : axis === "y" ? [u, a, v] : [u, v, a]);
  const n = profile.length;
  const centre = [0, 1].map((i) => profile.reduce((s, p) => s + p[i], 0) / n);
  const faces = profile.map((p, i) => {
    const q = profile[(i + 1) % n];
    let nu = q[1] - p[1];
    let nv = p[0] - q[0];
    if (nu * ((p[0] + q[0]) / 2 - centre[0]) + nv * ((p[1] + q[1]) / 2 - centre[1]) < 0) { nu = -nu; nv = -nv; }
    const len = Math.hypot(nu, nv) || 1;
    const normal = point([nu / len, nv / len], 0);
    return { normal, seen: dot3(normal, VIEW) > 1e-6, quad: [point(p, from), point(q, from), point(q, to), point(p, to)] };
  });
  const capNormal = point([0, 0], 1);
  const near = dot3(capNormal, VIEW) > 0 ? to : from;
  const far = near === to ? from : to;
  const cap = profile.map((p) => point(p, near));
  const tonal = (normal) => (normal[2] > 0.72 ? "iso-top" : `iso-shade" data-shade="${Math.min(3, Math.max(0, Math.floor(((normal[0] * LIGHT[0] + normal[1] * LIGHT[1] + 1) / 2) * 4)))}`);
  const out = [];
  for (const face of faces) if (face.seen) out.push(shape(poly(face.quad), tonal(face.normal)));
  out.push(shape(poly(cap), tonal(capNormal)));
  const edges = [];
  faces.forEach((face, i) => {
    const before = faces[(i + n - 1) % n];
    if (face.seen !== before.seen) edges.push(poly([point(profile[i], from), point(profile[i], to)], false));
    edges.push(poly([point(profile[i], face.seen ? far : near), point(profile[(i + 1) % n], face.seen ? far : near)], false));
  });
  if (seam) out.push(line(poly(cap), "lo"));
  out.push(line(edges.join(""), tone));
  return `<g class="iso-solid"${lit ? ' data-lit=""' : ""}>${out.join("")}</g>`;
}

const halfX = (zc, r, x0, x1, options) => prism(circle(0, zc, r, 90, 270, 14).map(([y, z]) => [y, z]).map(([y, z]) => [Math.min(0, y), z]), "x", x0, x1, options);
const section = (x0, x1, z0, z1) => shape(xz(rect(x0, x1, z0, z1)), "lt-cut");
const screw = (x, y, z, r = 3) => shape(xz(circle(x, z, r), y), "lt-screw") + k.lineSvg(xz([[x - r * 0.7, z - r * 0.4], [x + r * 0.7, z + r * 0.4]], y, false), { tone: "mid", free: true });

const text = (point, value, cls = "", anchor = "middle") =>
  `<text class="lt-t ${cls}" x="${point[0].toFixed(1)}" y="${point[1].toFixed(1)}" text-anchor="${anchor}">${value}</text>`;

function ground() {
  const out = [`<path class="iso-halo" d="${poly([[-122, -32, 2], [44, -32, 2], [44, 8, 2], [-122, 8, 2]])}"/>`];
  out.push(prism([[-124, -34], [-38, -34], [-38, 8], [-124, 8]], "z", -2, 8, { tone: "lo" }));
  out.push(prism([[-108, -20], [-96, -20], [-96, -6], [-108, -6]], "z", 8, 18, { tone: "lo" }));
  out.push(prism([[-66, -20], [-54, -20], [-54, -6], [-66, -6]], "z", 8, 18, { tone: "lo" }));
  return out.join("");
}

function tankBack() {
  const out = [];
  out.push(shape(poly([[-110, -30, FLOOR], [-50, -30, FLOOR], [-50, -30, TOP], [-110, -30, TOP]]), "lt-back"));
  out.push(shape(poly([[-110, -30, FLOOR], [-110, 0, FLOOR], [-110, 0, TOP], [-110, -30, TOP]]), "lt-side"));
  out.push(shape(poly([[-110, -30, FLOOR], [-50, -30, FLOOR], [-50, 0, FLOOR], [-110, 0, FLOOR]]), "lt-side"));
  out.push(line([1, 2, 3].map((h) => poly([[-110, 0, Z0 + ZS * h], [-110, -30, Z0 + ZS * h], [-50, -30, Z0 + ZS * h]], false)).join(""), "lo"));
  return out.join("");
}

function tankWalls() {
  const out = [];
  out.push(prism([[-116, -30], [-110, -30], [-110, 0], [-116, 0]], "z", 18, TOP, { tone: "mid" }));
  out.push(prism([[-50, -30], [-44, -30], [-44, 0], [-50, 0]], "z", 43, TOP, { tone: "mid" }));
  out.push(section(-116, -110, 18, TOP), section(-50, -44, 43, TOP), section(-116, -44, 18, FLOOR));
  return out.join("");
}

function scale() {
  const out = [];
  for (let i = 0; i <= 6; i++) {
    const z = Z0 + (ZS * i) / 2;
    out.push(k.lineSvg(xz([[i % 2 ? -121 : -125, z], [-116, z]], 0, false), { tone: i % 2 ? "mid" : "hi", free: "start" }));
    if (i % 2 === 0) {
      const [x, y] = at(-128, 0, z);
      out.push(text([x, y + 5], i === 6 ? `3 ${T.metre}` : String(i / 2), "", "end"));
    }
  }
  return out.join("");
}

function connection() {
  const out = [];
  out.push(halfX(Z0, 13, -46, -22));
  out.push(section(-50, -22, 17, FLOOR), section(-50, -22, 37, 43));
  out.push(halfX(Z0, 27, -22, -14));
  out.push(halfX(Z0, 27, -13, -6));
  out.push(halfX(Z0, 26, -6, 30));
  out.push(shape(xz([[-50, FLOOR], [-6, FLOOR], [-6, MEM_LO], [MEM_X, MEM_LO], [MEM_X, MEM_HI], [-6, MEM_HI], [-6, 37], [-50, 37]]), "lt-hole"));
  out.push(shape(xz(rect(MEM_X, 27, MEM_LO, MEM_HI)), "lt-hole"));
  out.push(line(xz([[-13.5, 3], [-13.5, FLOOR]], 0, false) + xz([[-13.5, 37], [-13.5, 57]], 0, false), "mid"));
  for (const z of [10, 50]) out.push(screw(-18, 0, z), screw(-9.5, 0, z));
  return out.join("");
}

function neck() {
  const out = [];
  const half = circle(22, 0, 10, 180, 360, 14);
  out.push(prism(half, "z", 55, 80));
  out.push(section(12, 32, 55, 80));
  out.push(shape(xz(rect(17, 27, 52, 80)), "lt-hole"));
  out.push(prism(circle(22, 0, 13, 180, 360, 14), "z", 60, 66));
  out.push(section(9, 17, 60, 66), section(27, 35, 60, 66));
  return out.join("");
}

function head() {
  const out = [];
  out.push(prism(circle(22, 108, 37, 0, 360, 44), "y", -26, 0, { tone: "hi", seam: false }));
  out.push(prism(circle(22, 108, 33, 0, 360, 44), "y", 0, 4, { tone: "mid" }));
  out.push(shape(xz(circle(22, 108, 28), 4), "lt-face"));
  for (const [x, z] of [[22, 77.5], [22, 138.5]]) out.push(screw(x, 4, z, 2));
  out.push(text(at(22, 4, 119), "LT1", "lt-name"));
  const [x, y] = at(22, 4, 100);
  out.push(`<text class="lt-t lt-value" data-value x="${x.toFixed(1)}" y="${(y + 3).toFixed(1)}" text-anchor="middle">${decimal("12.0")}</text>`);
  out.push(text(at(22, 4, 86), T.ma, "lt-unit"));
  return out.join("");
}

const OUT_WIRES = [
  { z: 119, sign: "+", route: [[66, 119], [112, 119]] },
  { z: 98, sign: "−", route: [[112, 98], [66, 98]] },
];

function terminals() {
  const out = [];
  out.push(prism([[52, -16], [73, -16], [73, 0], [52, 0]], "z", 88, 129, { tone: "mid" }));
  out.push(line(xz([[52, 108.5], [73, 108.5]], 0, false), "mid"));
  for (const wire of OUT_WIRES) {
    out.push(k.lineSvg(xz(wire.route, 0, false), { tone: "hi", className: "lt-cable", free: true }));
    out.push(k.lineSvg(xz(wire.route, 0, false), { tone: "lit", className: "lt-flow", free: true }));
    out.push(screw(63, 0, wire.z, 5.5));
    out.push(text(at(92, 0, wire.z + 5), wire.sign, "lt-sign"));
  }
  out.push(k.lineSvg(xz([[110, 123.5], [115.5, 119], [110, 114.5]], 0, false) + xz([[110, 102.5], [115.5, 98], [110, 93.5]], 0, false), { tone: "hi", className: "lt-tip", free: true }));
  out.push(text(at(90, 0, 80), decimal(`4–20 ${T.ma}`), "lt-hi"));
  out.push(text(at(90, 0, 67), T.cabinet));
  return out.join("");
}

function gaugeLabel() {
  const [x, y] = at(38, 0, 14.5);
  return `<path class="lt-leader" data-leader/>` + text([x, y + 5], T.gauges, "lt-warm", "start");
}

function membraneLabel() {
  const out = [k.lineSvg(xz([[MEM_X + 2, -9], [MEM_X + 2, MEM_LO]], 0, false), { tone: "hi", free: true }), k.dotsSvg([at(MEM_X + 2, 0, MEM_LO)], { size: 2, tone: "hi" })];
  const [x, y] = at(MEM_X + 2, 0, -9);
  out.push(text([x, y + 16], T.membrane, "lt-hi"), text([at(-80, 0, 0)[0], y + 16], T.tank));
  return out.join("");
}

const svg = k.figureSvg({
  width: WIDTH,
  height: HEIGHT,
  label: T.label,
  body: [
    ground(),
    tankBack(),
    tankWalls(),
    connection(),
    `<defs><clipPath id="lt-clip"><path data-clip/></clipPath></defs>`,
    `<g><path class="lt-surface" data-surface/><g clip-path="url(#lt-clip)"><path class="lt-water" data-water/><path class="lt-arrows" data-arrows/></g><path class="lt-waterline" data-waterline/></g>`,
    scale(),
    `<g><path class="lt-mem-face" data-mem-face/><path class="lt-mem" data-mem/><path class="lt-signal" data-signal/><path class="lt-signal-flow lt-flow" data-signal-flow/><path class="lt-gauge" data-gauge/></g>`,
    neck(),
    `<path class="lt-signal" d="${xz([[22, 55], [22, 80]], 0, false)}"/><path class="lt-signal-flow lt-flow" d="${xz([[22, 55], [22, 80]], 0, false)}"/>`,
    head(),
    terminals(),
    membraneLabel(),
    gaugeLabel(),
    `<g class="lt-grip" data-grip><circle r="13"/><path d="M-4.5 -3L0 -8L4.5 -3M-4.5 3L0 8L4.5 3"/></g>`,
  ],
});

const xs = [at(-124, 0, 0)[0], at(-44, 0, 0)[0]];
const box = { left: (xs[0] / WIDTH) * 100, width: ((xs[1] - xs[0]) / WIDTH) * 100, top: (at(-80, -30, TOP)[1] / HEIGHT) * 100, bottom: 100 - (at(-80, 0, FLOOR)[1] / HEIGHT) * 100 };
const pct = (v) => `${v.toFixed(2)}%`;

const CSS = `
.iso{--lt-blue:#6b9bff;--lt-water:#6b9bff5c;--lt-surface:#9dbcff80;--lt-warm:#ffb84a}
.iso[data-theme="light"]{--lt-blue:#2f54cf;--lt-water:#3e63dd47;--lt-surface:#3e63dd2e;--lt-warm:#a35800}
.lt-back{fill:var(--anatomy-shade-2);stroke:var(--anatomy-lo);stroke-width:var(--anatomy-weight)}
.lt-side{fill:var(--anatomy-shade-0);stroke:var(--anatomy-lo);stroke-width:var(--anatomy-weight)}
.lt-cut{fill:var(--anatomy-lit-top);stroke:var(--anatomy-mid);stroke-width:1}
.iso[data-theme="light"] .lt-cut{fill:#cfcfcb}
.lt-hole{fill:var(--anatomy-paper);stroke:var(--anatomy-mid);stroke-width:1}
.lt-water{fill:var(--lt-water);stroke:none}
.lt-surface{fill:var(--lt-surface);stroke:var(--lt-blue);stroke-width:1}
.lt-waterline{fill:none;stroke:var(--lt-blue);stroke-width:2.4;stroke-linecap:round}
.lt-arrows{fill:none;stroke:var(--lt-blue);stroke-width:2.2;stroke-linecap:round;stroke-linejoin:round}
.lt-mem-face{fill:var(--anatomy-hi);fill-opacity:.28;stroke:var(--anatomy-hi);stroke-width:1}
.lt-mem{fill:none;stroke:var(--anatomy-lit);stroke-width:4.5;stroke-linecap:round}
.lt-gauge{fill:none;stroke:var(--lt-warm);stroke-width:4;stroke-linecap:butt}
.lt-signal{fill:none;stroke:var(--anatomy-mid);stroke-width:1.2;stroke-linejoin:round}
.iso-line.lt-cable{stroke-width:3;stroke:var(--anatomy-mid)}
.lt-flow{fill:none;stroke-linecap:round;stroke-dasharray:.1 11}
.iso-line.lt-flow,.lt-signal-flow{stroke:var(--lt-blue);stroke-width:5}
.lt-signal-flow{stroke-width:4}
.lt-screw{fill:var(--anatomy-top);stroke:var(--anatomy-mid);stroke-width:1}
.lt-face{fill:var(--anatomy-page);stroke:var(--anatomy-hi);stroke-width:1}
.lt-t{fill:var(--anatomy-text);font:14px var(--anatomy-mono)}
.lt-hi{fill:var(--anatomy-strong)}
.lt-warm{fill:var(--lt-warm)}
.lt-leader{fill:none;stroke:var(--lt-warm);stroke-width:1.2}
.iso-line.lt-tip{stroke-width:2.4;stroke-linecap:round;stroke-linejoin:round}
.iso-plate .iso-plate-corner{font-size:13px;letter-spacing:0}
.iso-plate .iso-plate-corner[data-corner="fig"],.iso-plate .iso-plate-corner[data-corner="readout"]{color:var(--anatomy-strong)}
.iso-plate .iso-plate-corner[data-corner="hint"]{color:var(--lt-blue);text-transform:none;letter-spacing:0}
.lt-name,.lt-unit{fill:var(--anatomy-text)}
.lt-value{fill:var(--anatomy-strong);font-size:25px;font-weight:700;font-variant-numeric:tabular-nums}
.lt-sign{fill:var(--anatomy-strong);font-size:18px}
.lt-grip{pointer-events:none}
.lt-grip circle{fill:var(--anatomy-card);stroke:var(--lt-blue);stroke-width:2}
.lt-grip path{fill:none;stroke:var(--lt-blue);stroke-width:2;stroke-linecap:round;stroke-linejoin:round}
.iso-stage{position:relative;cursor:ns-resize;touch-action:pan-y;user-select:none;-webkit-user-select:none;outline-offset:4px}
.lt-hit{position:absolute;touch-action:none;left:${pct(box.left)};width:${pct(box.width)};top:${pct(box.top)};bottom:${pct(box.bottom)}}
@media (max-width:560px){.lt-t{font-size:16.5px}.lt-value{font-size:25px}.lt-sign{font-size:20px}.iso-plate .iso-plate-corner[data-corner="hint"]{bottom:22px}}
`;

const live = `
const P = ${JSON.stringify(P)};
const Z0 = ${Z0}, ZS = ${ZS}, FLOOR = ${FLOOR}, TOP = ${TOP}, BULGE = ${BULGE}, MX = ${MEM_X}, LO = ${MEM_LO}, HI = ${MEM_HI}, HEIGHT = ${HEIGHT}, START = ${START};
const T = ${JSON.stringify(T)};
const RU = ${locale === "ru"};
const stage = document.querySelector(".iso-stage");
const svg = stage.querySelector("svg");
const $ = (name) => svg.querySelector("[data-" + name + "]");
const nodes = { clip: $("clip"), surface: $("surface"), water: $("water"), arrows: $("arrows"), waterline: $("waterline"), memFace: $("mem-face"), mem: $("mem"), signal: $("signal"), signalFlow: $("signal-flow"), gauge: $("gauge"), leader: $("leader"), grip: $("grip"), value: $("value") };
const flows = [...svg.querySelectorAll(".lt-flow")];
const readout = document.querySelector("[data-readout]");
const still = matchMedia("(prefers-reduced-motion: reduce)");
const num = (v) => RU ? v.toFixed(1).replace(".", ",") : v.toFixed(1);
const pt = (x, y, z) => iso([x, y, z], P);
const path = (points, closed) => pathOf(points.map((p) => pt(p[0], p[1], p[2])), closed);
const memX = (z, bulge) => { const t = (z - LO) / (HI - LO); return MX + bulge * 4 * t * (1 - t); };
const curve = (bulge) => Array.from({ length: 21 }, (_, i) => { const z = LO + ((HI - LO) * i) / 20; return [memX(z, bulge), z]; });
let level = START, target = START, phase = 0, offset = 0;
let frame = 0, last = 0, visible = false, touring = !still.matches, dragging = false, idle = 0;
function draw() {
  const h = level, bulge = BULGE * h / 3, z = Z0 + ZS * h, mA = 4 + 16 * h / 3;
  const front = curve(bulge);
  nodes.clip.setAttribute("d", path([[-130, 0, -10], [40, 0, -10], [40, 0, z], [-130, 0, z]], true));
  const water = [[-110, FLOOR], [-6, FLOOR], [-6, LO], ...front, [-6, HI], [-6, 37], [-50, 37], [-50, TOP], [-110, TOP]];
  nodes.water.setAttribute("d", path(water.map((p) => [p[0], 0, p[1]]), true));
  nodes.surface.setAttribute("d", path([[-110, -30, z], [-50, -30, z], [-50, 0, z], [-110, 0, z]], true));
  nodes.waterline.setAttribute("d", path([[-110, 0, z], [-50, 0, z]], false));
  let arrows = "";
  if (h > 0.04) for (const az of [17, 30, 43]) {
    const tip = memX(az, bulge) - 3.5, from = tip - 4 - 15 * h / 3;
    arrows += path([[from, 0, az], [tip, 0, az]], false) + path([[tip - 4, 0, az + 3.4], [tip, 0, az], [tip - 4, 0, az - 3.4]], false);
  }
  nodes.arrows.setAttribute("d", arrows);
  nodes.memFace.setAttribute("d", path([...front.map((p) => [p[0], 0, p[1]]), ...front.slice().reverse().map((p) => [p[0], -15, p[1]])], true));
  nodes.mem.setAttribute("d", path(front.map((p) => [p[0], 0, p[1]]), false));
  const patch = (a, b) => path([a, (a + b) / 2, b].map((gz) => [memX(gz, bulge) + 3.2, 0, gz]), false);
  nodes.gauge.setAttribute("d", patch(13, 21) + patch(39, 47));
  nodes.leader.setAttribute("d", path([[memX(14.5, bulge) + 3.2, 0, 14.5], [36, 0, 14.5]], false));
  const lead = (gz) => path([[memX(gz, bulge) + 4, 0, gz], [22, 0, gz], [22, 0, 55]], false);
  nodes.signal.setAttribute("d", lead(17) + lead(43));
  nodes.signalFlow.setAttribute("d", lead(17));
  const g = pt(-80, 0, z);
  nodes.grip.setAttribute("transform", "translate(" + g[0].toFixed(1) + " " + g[1].toFixed(1) + ")");
  nodes.value.textContent = num(mA);
  const out = T.level + " " + num(h) + " " + T.metre + " → " + num(mA) + " " + T.ma;
  if (readout.textContent !== out) readout.textContent = out;
  stage.setAttribute("aria-valuenow", h.toFixed(1));
  stage.setAttribute("aria-valuetext", out);
  for (const f of flows) f.style.strokeDashoffset = (-offset).toFixed(1);
}
const tour = (t) => 1.6 - Math.cos(t) * 1;
function tick(now) {
  const dt = last ? Math.min((now - last) / 1000, 1 / 30) : 1 / 60;
  last = now;
  const calm = still.matches;
  if (touring && !calm) { phase += dt * Math.PI * 2 / 12; target = tour(phase); }
  level = calm ? target : level + (target - level) * (1 - Math.exp(-dt / (dragging ? 0.05 : 0.18)));
  if (Math.abs(target - level) < 0.002) level = target;
  if (!calm) offset = (offset + dt * (4 + 16 * level / 3) * 2.2) % 111;
  draw();
  frame = visible && (!calm || level !== target) ? requestAnimationFrame(tick) : 0;
}
const run = () => { if (!frame && visible) { last = 0; frame = requestAnimationFrame(tick); } };
const hold = () => { touring = false; clearTimeout(idle); };
const rest = () => { clearTimeout(idle); if (!still.matches) idle = setTimeout(() => { phase = Math.acos(Math.max(-1, Math.min(1, 1.6 - level))); touring = true; run(); }, 6000); };
const set = (value) => { target = Math.round(Math.max(0, Math.min(3, value)) * 10) / 10; if (still.matches) level = target; draw(); run(); };
const fromPointer = (event) => {
  const r = svg.getBoundingClientRect();
  const y = (event.clientY - r.top) / r.height * HEIGHT;
  const y0 = pt(-80, 0, Z0)[1], y3 = pt(-80, 0, Z0 + ZS * 3)[1];
  set((y0 - y) / (y0 - y3) * 3);
};
stage.addEventListener("pointerdown", (event) => {
  if (event.pointerType === "touch" && !event.target.closest(".lt-hit")) return;
  dragging = true; hold(); stage.setPointerCapture?.(event.pointerId); fromPointer(event);
});
stage.addEventListener("pointermove", (event) => { if (dragging) fromPointer(event); });
const drop = () => { if (dragging) { dragging = false; rest(); } };
stage.addEventListener("pointerup", drop);
stage.addEventListener("pointercancel", drop);
stage.addEventListener("keydown", (event) => {
  const step = { ArrowUp: 0.1, ArrowRight: 0.1, ArrowDown: -0.1, ArrowLeft: -0.1, PageUp: 0.5, PageDown: -0.5, Home: -3, End: 3 }[event.key];
  if (step === undefined) return;
  event.preventDefault(); hold(); set((Math.abs(target * 10 - Math.round(target * 10)) < 0.01 ? target : level) + step); rest();
});
new IntersectionObserver((entries) => { visible = entries[entries.length - 1].isIntersecting; if (visible) run(); }, { rootMargin: "120px 0px" }).observe(stage);
phase = Math.acos(0.1);
still.addEventListener("change", () => { touring = !still.matches; if (still.matches) { level = target = START; draw(); } run(); });
draw();
`;

const body = k.plateHtml({
  fig: T.title,
  hint: T.hint,
  readout: decimal(`${T.level} ${START} ${T.metre} → 12.0 ${T.ma}`),
  body: `<div class="iso-stage" tabindex="0" role="slider" aria-orientation="vertical" aria-valuemin="0" aria-valuemax="3" aria-valuenow="${START}" aria-label="${T.stage}">${svg}<div class="lt-hit" aria-hidden="true"></div></div>`,
});

publish("level-sensor", { title: T.title, body, script: live, css: CSS });
