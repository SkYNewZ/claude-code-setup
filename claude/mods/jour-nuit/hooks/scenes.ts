import { PLATE, WRECK } from './plate'

type K = Record<string, string>

const HEAD = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1000" preserveAspectRatio="xMidYMid slice">'
// steps() caps each animation at a few repaints per second: the scene moves slowly anyway
const CSS = `<style>.n{display:none}@media (prefers-color-scheme: dark){.d{display:none}.n{display:inline}}
.t1,.t2,.t3{animation:tw 8s steps(16) infinite alternate}.t2{animation-duration:11s;animation-delay:-4s}.t3{animation-duration:14s;animation-delay:-9s}@keyframes tw{to{opacity:.25}}
.cl{animation:drift 320s steps(3200) infinite}.cl2{animation:drift 440s steps(4400) infinite -220s}@keyframes drift{from{transform:translateX(-500px)}to{transform:translateX(2100px)}}
.boat{animation:sail 240s steps(1200) infinite alternate}@keyframes sail{to{transform:translateX(280px)}}
.mist{animation:mist 90s steps(450) infinite alternate}@keyframes mist{to{transform:translateX(-140px)}}
.g{animation:gl 5s steps(10) infinite alternate}.g2{animation:gl 7s steps(14) infinite alternate-reverse}@keyframes gl{to{opacity:.15}}
.beam{animation:beam 6s steps(24) infinite}@keyframes beam{0%,100%{opacity:.1}50%{opacity:.65}}
.bird{animation:fly 160s steps(1600) infinite}@keyframes fly{from{transform:translate(-200px,0)}to{transform:translate(1900px,-150px)}}
.sw{transform-box:view-box;animation:sw 11s ease-in-out infinite alternate}@keyframes sw{from{transform:rotate(-1.6deg)}to{transform:rotate(1.6deg)}}
.dv{animation:dv 50s steps(250) infinite alternate}@keyframes dv{to{transform:translate(-30px,14px)}}
.shoal{animation:shoal 30s steps(150) infinite alternate}@keyframes shoal{to{transform:translate(-70px,20px)}}
.ray{animation:ray 12s steps(36) infinite alternate}.ray:nth-child(2n){animation-delay:-6s}@keyframes ray{to{opacity:.4}}</style>`

function rng(seed: number) {
  let a = seed >>> 0
  return () => {
    a = (a + 0x6d2b79f5) >>> 0
    let t = Math.imul(a ^ (a >>> 15), a | 1)
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61)
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}
const n = (v: number) => Math.round(v)
const rgb = (s: string) => [1, 3, 5].map(i => parseInt(s.slice(i, i + 2), 16)) as [number, number, number]
export function mix(a: string, b: string, t: number) {
  const x = rgb(a), y = rgb(b)
  return '#' + x.map((v, i) => n(v + (y[i]! - v) * t).toString(16).padStart(2, '0')).join('')
}
const grad = (id: string, stops: [number, string][]) =>
  `<linearGradient id="${id}" x2="0" y2="1">${stops.map(([o, c]) => `<stop offset="${o}" stop-color="${c}"/>`).join('')}</linearGradient>`
const glow = (id: string, cx: number, cy: number, r: number, color: string, a: number) =>
  `<radialGradient id="${id}"><stop offset="0" stop-color="${color}" stop-opacity="${a}"/><stop offset=".35" stop-color="${color}" stop-opacity="${(a * 0.45).toFixed(2)}"/><stop offset="1" stop-color="${color}" stop-opacity="0"/></radialGradient><circle cx="${cx}" cy="${cy}" r="${r}" fill="url(#${id})"/>`
const ellipse = (cx: number, cy: number, rx: number, ry: number) =>
  `M${n(cx - rx)} ${n(cy)}a${n(rx)} ${n(ry)} 0 1 0 ${n(2 * rx)} 0a${n(rx)} ${n(ry)} 0 1 0 ${n(-2 * rx)} 0Z`

function stars(seed: number, count: number, maxY: number, color: string) {
  const r = rng(seed)
  let s = `<g fill="${color}">`
  for (let i = 0; i < count; i++) {
    const big = r() < 0.15
    s += `<circle class="t${(i % 3) + 1}" cx="${n(r() * 1600)}" cy="${n(r() * maxY)}" r="${big ? 2.2 : r() < 0.5 ? 1.1 : 1.5}"${big ? '' : ` opacity="${(0.4 + r() * 0.5).toFixed(2)}"`}/>`
  }
  return s + '</g>'
}

function hills(seed: number, base: number, amp: number, step = 40, f1 = 300, f2 = 110) {
  const r = rng(seed), o = r() * 10
  const y = (x: number) => base - amp * (0.6 * Math.sin(x / f1 + o) + 0.3 * Math.sin(x / f2 + o * 2) + 0.1 * Math.sin(x / 37 + o * 3))
  let d = `M0 1000`
  for (let x = 0; x <= 1600; x += step) d += `L${x} ${n(y(x))}`
  return { d: d + 'L1600 1000Z', y }
}

function conifer(x: number, y: number, h: number, w: number) {
  const tiers = 3, right: string[] = [], left: string[] = []
  for (let i = 1; i <= tiers; i++) {
    const yi = y - h * 0.12 - (h * 0.88) * (1 - i / tiers), wo = (w / 2) * (0.35 + 0.65 * i / tiers), wi = wo * 0.45
    right.push(`L${n(x + wo)} ${n(yi)}`)
    if (i < tiers) right.push(`L${n(x + wi)} ${n(yi - h * 0.04)}`)
    left.unshift(`L${n(x - wo)} ${n(yi)}`)
    if (i < tiers) left.unshift(`L${n(x - wi)} ${n(yi - h * 0.04)}`)
  }
  return `M${n(x)} ${n(y - h)}${right.join('')}L${n(x + w * 0.05)} ${n(y - h * 0.12)}L${n(x + w * 0.05)} ${n(y)}L${n(x - w * 0.05)} ${n(y)}L${n(x - w * 0.05)} ${n(y - h * 0.12)}${left.join('')}Z`
}

function forestLayer(seed: number, ground: (x: number) => number, h: number, gap: number, xs?: [number, number][]) {
  const r = rng(seed)
  let d = ''
  for (let x = -20; x < 1620; x += gap * (0.6 + r() * 0.8)) {
    if (xs && !xs.some(([a, b]) => x >= a && x <= b)) continue
    const th = h * (0.7 + r() * 0.6)
    d += conifer(x, ground(x) + 6, th, th * (0.32 + r() * 0.1))
  }
  return d
}

function umbrellaPine(x: number, y: number, h: number, lean: number, dark: string, light: string, trunk: string) {
  const tx = x + lean * h * 0.35, ty = y - h
  const t = `<path d="M${n(x - 4)} ${n(y)}Q${n(x + lean * h * 0.1)} ${n(y - h * 0.55)} ${n(tx - 2)} ${n(ty + h * 0.1)}L${n(tx + 3)} ${n(ty + h * 0.1)}Q${n(x + lean * h * 0.1 + 6)} ${n(y - h * 0.55)} ${n(x + 5)} ${n(y)}Z" fill="${trunk}"/>`
  const w = h * 0.55
  const c1 = ellipse(tx, ty + h * 0.06, w, h * 0.13) + ellipse(tx - w * 0.5, ty + h * 0.1, w * 0.5, h * 0.09) + ellipse(tx + w * 0.55, ty + h * 0.08, w * 0.45, h * 0.1)
  const c2 = ellipse(tx - w * 0.15, ty - h * 0.02, w * 0.7, h * 0.09) + ellipse(tx + w * 0.35, ty, w * 0.4, h * 0.07)
  return `${t}<path d="${c1}" fill="${dark}"/><path d="${c2}" fill="${light}"/>`
}

function cloud(x: number, y: number, s: number) {
  return ellipse(x, y, 140 * s, 22 * s) + ellipse(x - 40 * s, y - 14 * s, 60 * s, 26 * s) + ellipse(x + 30 * s, y - 20 * s, 70 * s, 32 * s) + ellipse(x + 90 * s, y - 6 * s, 50 * s, 18 * s)
}

function seaLines(seed: number, top: number, bottom: number, count: number, x0 = 0, x1 = 1600) {
  const r = rng(seed)
  let d = ''
  for (let i = 0; i < count; i++) {
    const t = Math.pow(r(), 1.5), y = top + 6 + t * (bottom - top), len = 14 + t * 90
    d += `M${n(x0 + r() * (x1 - x0))} ${n(y)}h${n(len)}`
  }
  return d
}

function glints(cx: number, top: number, bottom: number, color: string, seed: number) {
  const r = rng(seed)
  let a = '', b = ''
  for (let y = top + 8; y < bottom; y += 10 + (y - top) * 0.06) {
    const w = 10 + r() * 60 * (1 - (y - top) / (bottom - top) * 0.4)
    const piece = `M${n(cx - w / 2 + (r() - 0.5) * 50)} ${n(y)}h${n(w)}`
    if (r() < 0.5) a += piece
    else b += piece
  }
  return `<g stroke="${color}" stroke-width="3" stroke-linecap="round"><path class="g" d="${a}"/><path class="g2" d="${b}"/></g>`
}

function birds(color: string) {
  return `<g class="bird" fill="none" stroke="${color}" stroke-width="2.5" stroke-linecap="round"><path d="M0 260q8-8 16 0q8-8 16 0"/><path d="M50 285q6-6 12 0q6-6 12 0"/><path d="M28 310q5-5 10 0q5-5 10 0"/></g>`
}

function calanque(m: string, k: K) {
  const night = m === 'n'
  const cliffTop = (x: number) => (x < 200 ? 250 + x * 0.25 : x < 360 ? 300 + (x - 200) * 0.4 : 364 + (x - 360) * 1.05)
  let s = `<defs>${grad(m + 'sky', [[0, k.sky0!], [0.7, k.sky1!], [1, k.sky2!]])}${grad(m + 'sea', [[0, k.sea0!], [1, k.sea1!]])}</defs>`
  s += `<rect width="1600" height="620" fill="url(#${m}sky)"/>`
  s += night ? stars(11, 90, 540, '#eef2ff') : ''
  s += glow(m + 'g', 1250, night ? 150 : 170, night ? 240 : 420, k.glow!, night ? 0.35 : 0.8) + `<circle cx="1250" cy="${night ? 150 : 170}" r="${night ? 30 : 46}" fill="${k.sun}"/>`
  if (!night) s += `<path class="cl" d="${cloud(200, 150, 1)}" fill="#fff" opacity=".7"/><path class="cl2" d="${cloud(600, 250, 0.7)}" fill="#fff" opacity=".55"/>`
  s += `<path d="M960 602C1040 594 1100 576 1180 571C1260 566 1300 584 1380 578C1470 571 1540 563 1600 560V603Z" fill="${k.far}"/>`
  s += `<rect x="1186" y="552" width="7" height="20" fill="${k.tower}"/><rect x="1184" y="548" width="11" height="6" fill="${k.tower}"/>`
  if (night) s += `<path class="beam" d="M1190 551L1020 536L1020 566Z" fill="${k.lamp}"/><circle cx="1190" cy="551" r="4" fill="${k.lamp}"/>`
  s += `<rect y="600" width="1600" height="400" fill="url(#${m}sea)"/>`
  s += `<path d="${seaLines(3, 600, 1000, 70)}" stroke="${k.line}" stroke-width="2" stroke-linecap="round" opacity=".35"/>`
  s += glints(1250, 602, 820, k.glint!, 5)
  s += `<path d="M0 ${cliffTop(0)}C80 252 140 270 200 300C260 330 300 330 360 364C420 410 460 470 520 545C560 595 600 625 660 646L0 650Z" fill="${k.cliff}"/>`
  s += `<path d="M360 364C420 410 460 470 520 545C560 595 600 625 660 646L470 650C480 580 440 470 360 364Z" fill="${k.shade}"/>`
  s += `<path d="M60 330C110 340 170 350 240 380M30 420C120 430 200 440 300 470M80 520C170 520 260 540 380 570M150 600C250 600 340 610 450 630M300 400C320 450 330 520 320 600" stroke="${k.crev}" stroke-width="2" fill="none" opacity=".55"/>`
  s += `<path d="M0 648C200 640 420 650 662 646" stroke="${k.foam}" stroke-width="3" fill="none" opacity="${night ? 0.25 : 0.7}"/>`
  for (const [x, h, l] of [[30, 95, 0.3], [95, 125, -0.2], [170, 85, 0.4], [250, 110, -0.1], [330, 75, 0.3]] as const) {
    s += umbrellaPine(x, cliffTop(x) + 4, h, l, k.pine!, k.pine2!, k.trunk!)
  }
  s += `<g class="boat"><path d="M600 712L668 712L656 724L612 724Z" fill="${k.hull}"/><path d="M632 709L632 640L668 709Z" fill="${k.sail}"/><path d="M628 709L628 656L604 709Z" fill="${k.sail}" opacity=".85"/><path d="M606 730h58" stroke="${k.sail}" stroke-width="2" opacity=".3"/></g>`
  s += `<path d="M1160 1000C1200 920 1270 875 1360 862C1450 850 1530 880 1600 868V1000Z" fill="${k.rock}"/><path d="M1260 1000C1300 940 1360 905 1440 900C1500 897 1560 915 1600 912V1000Z" fill="${k.rock2}"/>`
  s += umbrellaPine(1470, 875, 270, -0.5, k.pine!, k.pine2!, k.trunk!)
  return s
}

function foret(m: string, k: K) {
  const night = m === 'n'
  let s = `<defs>${grad(m + 'sky', [[0, k.sky0!], [0.65, k.sky1!], [1, k.sky2!]])}<linearGradient id="${m}mist" x2="0" y2="1"><stop offset="0" stop-color="${k.mist}" stop-opacity="0"/><stop offset=".5" stop-color="${k.mist}"/><stop offset="1" stop-color="${k.mist}" stop-opacity="0"/></linearGradient></defs>`
  s += `<rect width="1600" height="1000" fill="url(#${m}sky)"/>`
  s += night ? stars(21, 110, 500, '#f2f5ff') : ''
  s += night
    ? glow(m + 'g', 1260, 160, 220, k.glow!, 0.3) + `<circle cx="1260" cy="160" r="28" fill="${k.sun}"/>`
    : glow(m + 'g', 1120, 430, 560, k.glow!, 0.95) + `<circle cx="1120" cy="430" r="44" fill="${k.sun}"/>`
  if (!night) s += `<path class="cl" d="${cloud(300, 170, 0.9)}" fill="#fff" opacity=".5"/>` + birds('#4a3b3b')
  const m1 = hills(1, 440, 110, 30, 260, 90), m2 = hills(2, 520, 80, 30, 330, 120)
  s += `<path d="${m1.d}" fill="${k.m1}"/><path d="${m2.d}" fill="${k.m2}"/>`
  s += `<rect class="mist" x="-100" y="500" width="1900" height="110" fill="url(#${m}mist)" opacity=".8"/>`
  const layers = [
    { g: hills(3, 610, 30, 40, 400, 150), h: 60, gap: 24 },
    { g: hills(4, 690, 40, 40, 350, 140), h: 90, gap: 32 },
    { g: hills(5, 790, 50, 40, 300, 160), h: 140, gap: 42 },
  ]
  layers.forEach((L, i) => {
    const c = mix(k.haze!, k.tree!, (i + 1) / 4)
    s += `<path d="${L.g.d}${forestLayer(10 + i, L.g.y, L.h, L.gap)}" fill="${c}"/>`
    if (i === 0) s += `<rect class="mist" x="-100" y="${night ? 640 : 630}" width="1900" height="90" fill="url(#${m}mist)" opacity=".6"/>`
    if (i === 1) {
      const y = L.g.y(1030)
      s += `<path d="M1010 ${n(y + 4)}V${n(y - 18)}L1030 ${n(y - 34)}L1050 ${n(y - 18)}V${n(y + 4)}Z" fill="${c}"/><rect x="1024" y="${n(y - 14)}" width="9" height="9" fill="${night ? k.lamp : mix(c, '#000000', 0.3)}"/>`
      if (night) s += `<circle cx="1028" cy="${n(y - 10)}" r="26" fill="${k.lamp}" opacity=".15"/>`
    }
  })
  const near = hills(6, 930, 50, 40, 260, 120)
  s += `<path d="${near.d}${forestLayer(20, near.y, 300, 40, [[-40, 330], [1270, 1640]])}" fill="${k.tree}"/>`
  return s
}

function peak(seed: number, px: number, py: number, wl: number, wr: number, base: number) {
  const r = rng(seed)
  const pts = (x0: number, y0: number, x1: number, y1: number, steps: number, jit: number) => {
    const out: [number, number][] = []
    for (let i = 1; i <= steps; i++) {
      const t = i / steps
      out.push([x0 + (x1 - x0) * t + (r() - 0.5) * jit, y0 + (y1 - y0) * t + (i < steps ? (r() - 0.5) * jit : 0)])
    }
    return out
  }
  const L = pts(px, py, px - wl, base, 9, 26), R = pts(px, py, px + wr, base, 9, 26)
  const ridge = pts(px, py, px + wr * 0.12, base, 8, 22)
  const P = (a: [number, number][]) => a.map(([x, y]) => `L${n(x)} ${n(y)}`).join('')
  const outline = `M${px} ${py}${P(R)}L${n(px - wl)} ${base}${P([...L].reverse().slice(1))}Z`
  const shade = `M${px} ${py}${P(R)}${P([...ridge].reverse().slice(1))}Z`
  const sl = Math.floor(L.length * 0.3), sr = Math.floor(R.length * 0.3)
  let snow = `M${px} ${py}${P(R.slice(0, sr))}`
  const lx = L[sl - 1]!, rx = R[sr - 1]!
  for (let i = 1; i < 6; i++) {
    const t = i / 6
    snow += `L${n(rx[0] + (lx[0] - rx[0]) * t)} ${n(rx[1] + (lx[1] - rx[1]) * t + (i % 2 ? 28 : -6) + r() * 14)}`
  }
  snow += `L${n(lx[0])} ${n(lx[1])}${P(L.slice(0, sl - 1).reverse())}Z`
    return { outline, shade, snow }
}

function lac(m: string, k: K) {
  const night = m === 'n'
  let s = `<defs>${grad(m + 'sky', [[0, k.sky0!], [0.7, k.sky1!], [1, k.sky2!]])}${grad(m + 'lake', [[0, k.lake0!], [1, k.lake1!]])}<clipPath id="${m}lk"><rect y="660" width="1600" height="340"/></clipPath><radialGradient id="${m}mw"><stop offset="0" stop-color="${k.glow}" stop-opacity=".16"/><stop offset="1" stop-color="${k.glow}" stop-opacity="0"/></radialGradient></defs>`
  s += `<rect width="1600" height="660" fill="url(#${m}sky)"/>`
  if (night) s += `<ellipse cx="700" cy="260" rx="950" ry="120" transform="rotate(-16 700 260)" fill="url(#${m}mw)"/>` + stars(31, 160, 560, '#f4f6ff')
  s += night
    ? glow(m + 'g', 1330, 140, 200, k.glow!, 0.3) + `<circle cx="1330" cy="140" r="24" fill="${k.sun}"/>`
    : glow(m + 'g', 1330, 150, 380, k.glow!, 0.8) + `<circle cx="1330" cy="150" r="42" fill="${k.sun}"/><path class="cl" d="${cloud(400, 160, 0.8)}" fill="#fff" opacity=".65"/><path class="cl2" d="${cloud(900, 110, 0.6)}" fill="#fff" opacity=".5"/>`
  const back = hills(7, 470, 70, 30, 220, 80)
  let land = `<path d="${back.d}" fill="${k.m1}"/>`
  for (const [seed, px, py, wl, wr] of [[1, 560, 230, 380, 300], [2, 860, 170, 320, 400], [3, 1160, 270, 330, 380]] as const) {
    const p = peak(seed, px, py, wl, wr, 660)
    land += `<path d="${p.outline}" fill="${k.rock}"/><path d="${p.shade}" fill="${k.rockShade}"/><path d="${p.snow}" fill="${k.snow}"/>`
  }
  const foot = hills(8, 620, 26, 40, 300, 100)
  land += `<path d="${foot.d}${forestLayer(40, foot.y, 50, 22)}" fill="${k.trees}"/>`
  s += `<g id="${m}land">${land}</g>`
  s += `<rect y="660" width="1600" height="340" fill="url(#${m}lake)"/>`
  s += `<g clip-path="url(#${m}lk)" opacity="${night ? 0.35 : 0.3}"><use href="#${m}land" transform="matrix(1 0 0 -1 0 1320)"/></g>`
  s += `<path d="${seaLines(9, 660, 1000, 60)}" stroke="${k.line}" stroke-width="2" stroke-linecap="round" opacity=".3"/>`
  s += glints(1330, 664, 900, k.glint!, 7)
  s += `<path d="M0 1000L0 880C120 870 260 900 380 960L440 1000Z${forestLayer(50, x => 880 + x * 0.12, 260, 40, [[-30, 300]])}" fill="${k.near}"/>`
  s += `<path d="M1600 1000L1600 860C1480 860 1360 900 1260 1000Z${forestLayer(51, x => 1000 - (x - 1260) * 0.42, 300, 44, [[1330, 1640]])}" fill="${k.near}"/>`
  return s
}

function village(m: string, k: K) {
  const night = m === 'n'
  const r = rng(77)
  let s = `<defs>${grad(m + 'sky', [[0, k.sky0!], [0.7, k.sky1!], [1, k.sky2!]])}</defs>`
  s += `<rect width="1600" height="1000" fill="url(#${m}sky)"/>`
  s += night ? stars(41, 100, 480, '#fff6e8') : ''
  s += night
    ? glow(m + 'g', 300, 170, 230, k.glow!, 0.3) + `<circle cx="300" cy="170" r="30" fill="${k.sun}"/>`
    : glow(m + 'g', 300, 200, 420, k.glow!, 0.8) + `<circle cx="300" cy="200" r="48" fill="${k.sun}"/><path class="cl" d="${cloud(700, 140, 0.8)}" fill="#fff" opacity=".6"/>` + birds('#5a4636')
  const f1 = hills(13, 560, 60, 30, 260, 90), f2 = hills(14, 620, 50, 30, 320, 120)
  s += `<path d="${f1.d}" fill="${k.h1}"/><path d="${f2.d}" fill="${k.h2}"/>`
  const hillY = (x: number) => 520 + Math.pow((x - 1080) / 420, 2) * 260
  s += `<path d="M560 1000L560 ${n(hillY(560))}C700 640 860 530 1080 520C1300 530 1460 640 1600 ${n(hillY(1600))}V1000Z" fill="${k.hill}"/>`
  let walls = ['', '', ''], roofs = '', wins = '', lit1 = '', lit2 = ''
  const houses: [number, number, number, number][] = []
  for (let row = 0; row < 4; row++) {
    const span = 180 + row * 70
    for (let x = 1080 - span; x < 1080 + span; x += 34 + r() * 26) {
      const w = 30 + r() * 30, h = 26 + r() * 22, y = hillY(x + w / 2) + row * 28 - 6
      houses.push([x, y, w, h])
    }
  }
  houses.sort((a, b) => a[1] - b[1])
  for (const [x, y, w, h] of houses) {
    const shade = Math.floor(r() * 3)
    walls[shade] += `M${n(x)} ${n(y)}v${n(-h)}h${n(w)}v${n(h)}Z`
    roofs += `M${n(x - 3)} ${n(y - h)}L${n(x + w * 0.5)} ${n(y - h - 9)}L${n(x + w + 3)} ${n(y - h)}Z`
    for (let wx = x + 6; wx < x + w - 8; wx += 14) {
      if (r() < 0.45) continue
      const piece = `M${n(wx)} ${n(y - h + 8)}h5v8h-5Z`
      wins += piece
      if (r() < 0.6) lit1 += piece
      else if (r() < 0.6) lit2 += piece
    }
  }
  s += walls.map((d, i) => `<path d="${d}" fill="${[k.wall0, k.wall1, k.wall2][i]}"/>`).join('')
  s += `<path d="${roofs}" fill="${k.roof}"/>`
  s += `<path d="M1072 470h22v-90h-22Z" fill="${k.wall1}"/><path d="M1068 380L1083 352L1098 380Z" fill="${k.roof}"/><path d="M1078 400h10v14h-10Z" fill="${night ? k.lamp : k.win}"/>`
  s += night
    ? `<path d="${lit1}" fill="${k.lamp}"/><path class="g" d="${lit2}" fill="${k.lamp}"/>`
    : `<path d="${wins}" fill="${k.win}"/>`
  let cyp = ''
  for (const [x, h] of [[820, 120], [850, 90], [1330, 130], [1360, 100], [1395, 140], [700, 110]] as const) {
    const y = hillY(x) + 30
    cyp += `M${x} ${n(y)}C${x - 13} ${n(y - h * 0.4)} ${x - 6} ${n(y - h * 0.85)} ${x} ${n(y - h)}C${x + 6} ${n(y - h * 0.85)} ${x + 13} ${n(y - h * 0.4)} ${x} ${n(y)}Z`
  }
  s += `<path d="${cyp}" fill="${k.cypress}"/>`
  let olives = ''
  for (let i = 0; i < 18; i++) {
    const x = 40 + i * 32 + r() * 20, y = 760 + r() * 30 - (i > 9 ? 0 : 0)
    olives += ellipse(x, y, 18 + r() * 8, 11 + r() * 4)
  }
  s += `<path d="M0 1000V720C200 700 420 720 600 760C760 790 900 800 1050 800L1600 790V1000Z" fill="${k.field}"/>`
  s += `<path d="${olives}" fill="${k.olive}"/>`
  let rows = ''
  const vx = 1000, vy = 790
  for (let i = -16; i <= 16; i++) {
    const a = i * 120, b = (i + 0.55) * 120
    rows += `M${n(vx + a * 0.08)} ${vy + 4}L${n(vx + b * 0.08)} ${vy + 4}L${n(vx + b * 2.4)} 1000L${n(vx + a * 2.4)} 1000Z`
  }
  s += `<path d="${rows}" fill="${k.lavender}"/>`
  return s
}


function fan(seed: number, x: number, y: number, size: number, depth = 5) {
  const r = rng(seed), w = ['', '', '']
  let tips = ''
  const up = -Math.PI / 2
  const go = (x0: number, y0: number, a: number, len: number, d: number): void => {
    a = a * 0.88 + up * 0.12
    const x1 = x0 + Math.cos(a) * len, y1 = y0 + Math.sin(a) * len, bend = (r() - 0.5) * len * 0.35
    const cx = (x0 + x1) / 2 - Math.sin(a) * bend, cy = (y0 + y1) / 2 + Math.cos(a) * bend
    w[Math.min(2, Math.floor((d - 1) / 2))] += `M${n(x0)} ${n(y0)}q${n(cx - x0)} ${n(cy - y0)} ${n(x1 - x0)} ${n(y1 - y0)}`
    if (d >= depth) {
      tips += `M${n(x1)} ${n(y1)}h.1`
      return
    }
    const sp = 0.22 + r() * 0.22
    go(x1, y1, a - sp, len * (0.74 + r() * 0.1), d + 1)
    go(x1, y1, a + sp, len * (0.74 + r() * 0.1), d + 1)
  }
  for (const a of depth > 5 ? [-0.75, -0.25, 0.25, 0.75] : [-0.55, 0, 0.55]) go(x, y, up + a, size * (0.3 - Math.abs(a) * 0.04), 1)
  return { w, tips }
}

function gorgon(seed: number, x: number, y: number, size: number, body: string, tip: string, delay: number, depth = 5) {
  const f = fan(seed, x, y, size, depth), sc = size / 220
  const widths = [6 * sc, 3.6 * sc, 2.4 * sc]
  return `<g class="sw" style="transform-origin:${x}px ${y}px;animation-delay:${delay}s" fill="none" stroke-linecap="round">${f.w
    .map((d, i) => `<path d="${d}" stroke="${body}" stroke-width="${widths[i]!.toFixed(1)}"/>`)
    .join('')}<path d="${f.tips}" stroke="${tip}" stroke-width="${Math.max(3, 4.5 * sc).toFixed(1)}"/></g>`
}


function plongeeScene() {
  const water = grad('pw', [[0, '#2a8fcc'], [0.5, '#0c5596'], [1, '#062a50']])
  const hazy = (c: string) => mix(c, '#1b5a8a', 0.45)
  const red = '#b3173c', redTip = '#ffd23a', yel = '#e6b21c', yelTip = '#fff0a0'
  let s = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 1067" preserveAspectRatio="xMidYMid slice">${CSS}`
  s += `<defs>${water}<linearGradient id="bm" gradientUnits="userSpaceOnUse" x1="1680" y1="80" x2="1300" y2="980"><stop offset="0" stop-color="#000"/><stop offset=".6" stop-color="#1a1a1a"/><stop offset="1" stop-color="#fff"/></linearGradient>`
  s += `<mask id="nm"><rect width="1600" height="1067" fill="#fff"/><path d="M1680 80L1760 1067L960 1000Z" fill="#c4c4c4"/><path d="M1680 80L1735 1067L995 1000Z" fill="#8a8a8a"/><path d="M1680 80L1710 1067L1030 1000Z" fill="#4e4e4e"/><path d="M1680 80L1690 1067L1060 1000Z" fill="url(#bm)"/></mask>`
  s += `<linearGradient id="ry" x2="0" y2="1"><stop offset="0" stop-color="#e4f8ff"/><stop offset="1" stop-color="#e4f8ff" stop-opacity="0"/></linearGradient><linearGradient id="bt" gradientUnits="userSpaceOnUse" x1="1680" y1="80" x2="1300" y2="980"><stop offset="0" stop-color="#fff4cf" stop-opacity=".3"/><stop offset="1" stop-color="#fff4cf" stop-opacity="0"/></linearGradient></defs>`
  s += `<g transform="scale(1.6)">${PLATE}</g>`
  s += `<g class="d" fill="url(#ry)">${[[600, 70, 260], [860, 50, 300], [1060, 60, 260], [1250, 45, 320]]
    .map(([x, w, spread], i) => `<path class="ray" opacity=".16" d="M${x} 40h${w}L${x! + w! + spread! * 0.5} 900H${x! - spread! * 0.5}Z" style="animation-delay:${-i * 3}s"/>`)
    .join('')}</g>`
  s += `<g class="d">${stars(62, 35, 1067, '#e8fbff')}</g>`
  s += gorgon(4, 1530, 520, 330, red, redTip, -2, 6)
  let wg = ''
  for (const [seed, x, y, size] of [[71, 560, 642, 80], [73, 850, 668, 72], [75, 780, 800, 70], [76, 1010, 812, 78]] as const) {
    wg += gorgon(seed, x, y, size, hazy(red), hazy(redTip), 0, 4).replace('class="sw" ', '')
  }
  s += `<g transform="translate(853 336)">${WRECK}</g><g transform="translate(853 336) scale(0.625)">${wg}</g>`
  let fish = ''
  const fr = rng(17)
  for (let i = 0; i < 22; i++) {
    const x = 1170 + fr() * 400, y = 70 + fr() * 200, k = 0.7 + fr() * 0.5
    fish += `M${n(x)} ${n(y)}c${n(8 * k)} ${n(-9 * k)} ${n(26 * k)} ${n(-9 * k)} ${n(34 * k)} 0c${n(-8 * k)} ${n(9 * k)} ${n(-26 * k)} ${n(9 * k)} ${n(-34 * k)} 0Zm${n(34 * k)} 0l${n(10 * k)} ${n(-8 * k)} ${n(-3 * k)} ${n(8 * k)} ${n(3 * k)} ${n(8 * k)}Z`
  }
  s += `<g class="d"><path class="shoal" d="${fish}" fill="#3a3c4e"/></g>`
  s += gorgon(1, 140, 660, 440, red, redTip, 0, 6) + gorgon(2, 320, 760, 170, yel, yelTip, -3) + gorgon(3, 60, 250, 130, yel, yelTip, -6, 4)
  s += gorgon(7, 1560, 1067, 200, red, redTip, -4)
  s += `<g class="n"><rect width="1600" height="1067" fill="#01070f" opacity=".88" mask="url(#nm)"/><path d="M1680 80L1690 1067L1060 1000Z" fill="url(#bt)"/>${stars(61, 50, 1067, '#7fe9ff')}</g>`
  return s + '</svg>'
}

const build = (f: (m: string, k: K) => string, day: K, night: K) =>
  `${HEAD}${CSS}<g class="d">${f('d', day)}</g><g class="n">${f('n', night)}</g></svg>`

export const SCENES = {
  plongee: plongeeScene(),
  calanque: build(calanque,
    { sky0: '#5f9fd0', sky1: '#bcd9ea', sky2: '#f3e6d2', glow: '#fff3c9', sun: '#fff1c4', far: '#9fb4bd', tower: '#f4efe6', sea0: '#3f9bb0', sea1: '#13607a', line: '#e8fbff', glint: '#fff6d6', shallow: '#62d1c6', cliff: '#eadcc2', shade: '#c4ad87', crev: '#9c8562', foam: '#ffffff', pine: '#2f4a2a', pine2: '#4a6b3a', trunk: '#5a3f2e', hull: '#7a3b2a', sail: '#fbf8f0', rock: '#b79d78', rock2: '#8f7556', lamp: '#ffd27a' },
    { sky0: '#050a18', sky1: '#132044', sky2: '#2a3658', glow: '#dfe6ff', sun: '#eef0e6', far: '#1f2944', tower: '#3a4566', sea0: '#14284a', sea1: '#060d1c', line: '#8aa4d6', glint: '#dfe6ff', shallow: '#1d3d5c', cliff: '#3d4a6c', shade: '#2a3452', crev: '#1c2440', foam: '#c9d6ff', pine: '#0f1528', pine2: '#18213a', trunk: '#121a2e', hull: '#0e1426', sail: '#c8cfe4', rock: '#1a2138', rock2: '#10162a', lamp: '#ffd27a' }),
  foret: build(foret,
    { sky0: '#8fb6d8', sky1: '#f3cfa8', sky2: '#f7dcb8', glow: '#ffe3a8', sun: '#fff0cc', m1: '#a9a6c0', m2: '#8d8fae', mist: '#fbeedd', haze: '#b8b6c6', tree: '#1f3a2c', lamp: '#ffcf70' },
    { sky0: '#030912', sky1: '#0f2233', sky2: '#1b3343', glow: '#d8ecff', sun: '#eef4ea', m1: '#1b2e40', m2: '#16273a', mist: '#5c7a8c', haze: '#1d3346', tree: '#050d12', lamp: '#ffc768' }),
  lac: build(lac,
    { sky0: '#3f7fc4', sky1: '#a9cdea', sky2: '#e6f0f5', glow: '#fff5d8', sun: '#fff8e6', m1: '#9db3c9', rock: '#8a8f9e', rockShade: '#5e6577', snow: '#f7fbff', trees: '#2b4636', lake0: '#6c9fc0', lake1: '#2a5674', line: '#eef8ff', glint: '#fffbe8', near: '#1a2c22' },
    { sky0: '#02050e', sky1: '#0c1730', sky2: '#1b2946', glow: '#cfdcff', sun: '#f1f3ea', m1: '#16213a', rock: '#2c3652', rockShade: '#1c2440', snow: '#a9b8d8', trees: '#0a1220', lake0: '#13213d', lake1: '#050a16', line: '#6f86b8', glint: '#e3eaff', near: '#03070f' }),
  village: build(village,
    { sky0: '#6fa6d6', sky1: '#d6e4ee', sky2: '#f6e7cf', glow: '#fff1c0', sun: '#fff3cc', h1: '#b9b6c9', h2: '#a3a68f', hill: '#a89a68', wall0: '#ead6b4', wall1: '#dcc29a', wall2: '#f2e3c8', roof: '#bf6a43', win: '#5a4636', cypress: '#2c3d24', field: '#8d9a55', olive: '#7f8f6a', lavender: '#8d6bb5', lamp: '#ffcc66' },
    { sky0: '#0a0718', sky1: '#231a40', sky2: '#3b2b52', glow: '#e8e0ff', sun: '#f3efe2', h1: '#2a2446', h2: '#231f3a', hill: '#2a2438', wall0: '#3e3550', wall1: '#352d47', wall2: '#463c5a', roof: '#2a2034', win: '#1c1628', cypress: '#0e0c18', field: '#1c1a2a', olive: '#1a1c28', lavender: '#3d2a5e', lamp: '#ffc760' }),
} as const
