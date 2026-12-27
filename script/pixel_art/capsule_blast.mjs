// The smoke of the capsule's blast, drawn ahead as one sheet the opening
// stamps on its canvas: one row per puff, one column per frame.
// app/frontend/lib/booster_smoke.ts reads the same cells.

const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map((v) => (v + 0.5) / 16)
const COLD = ["#8496a6", "#5f7284", "#435463", "#2c3a47"]
const LIT = ["#ffe0a6", "#e2a565", "#a8683f", "#5d4138"]
const PUFFS = [
  { radius: 20, frames: 11, seed: 4, warmth: 1 },
  { radius: 20, frames: 11, seed: 17, warmth: 1 },
  { radius: 32, frames: 15, seed: 8, warmth: 0.7 },
  { radius: 32, frames: 15, seed: 31, warmth: 0.7 },
  { radius: 12, frames: 9, seed: 6, warmth: 0.9 },
  { radius: 12, frames: 9, seed: 23, warmth: 0.9 },
]

const clamp = (v, low = 0, high = 1) => Math.min(high, Math.max(low, v))
const mix = (a, b, p) => a + (b - a) * p
const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16))

function hash(x, y, z) {
  let h = Math.imul(x, 374761393) ^ Math.imul(y, 668265263) ^ Math.imul(z, 1274126177)
  h = Math.imul(h ^ (h >>> 13), 1274126177)
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296
}

function noise(x, y, z) {
  const X = Math.floor(x), Y = Math.floor(y), Z = Math.floor(z)
  const smooth = (v) => v * v * (3 - 2 * v)
  const u = smooth(x - X), v = smooth(y - Y), w = smooth(z - Z)
  const layer = (k) => mix(mix(hash(X, Y, k), hash(X + 1, Y, k), u), mix(hash(X, Y + 1, k), hash(X + 1, Y + 1, k), u), v)
  return mix(layer(Z), layer(Z + 1), w)
}

function billow(x, y, z) {
  let sum = 0, weight = 0.58
  for (let octave = 0; octave < 3; octave++) {
    sum += weight * (1 - Math.abs(2 * noise(x, y, z) - 1))
    x = x * 2.1 + 7
    y = y * 2.1 + 3
    weight *= 0.48
  }
  return sum
}

function sheet(width, height) {
  const rgba = Buffer.alloc(width * height * 4)
  const set = (x, y, colour) => rgba.set([...colour, 255], (y * width + x) * 4)
  return { width, height, rgba, set }
}

// Four flat tones with a thin dithered seam between them, lit by the blast at first and cold after.
function drawPuff(set, left, top, { radius, seed, warmth }, p) {
  const spread = 0.38 + 0.44 * (1 - (1 - p) ** 2), grain = 2.2 / radius
  const ramp = COLD.map((cold, i) => rgb(cold).map((v, c) => Math.round(mix(v, rgb(LIT[i])[c], warmth * clamp(1 - p * 3.2)))))
  for (let y = 0; y < radius * 2; y++) {
    for (let x = 0; x < radius * 2; x++) {
      const dx = x - radius + 0.5, dy = y - radius + 0.5, reach = Math.hypot(dx, dy) / (radius * spread)
      if (reach > 1.2) continue
      const n = billow((dx * grain) / spread + seed, (dy * grain) / spread + seed, p * 0.8 + seed)
      if (reach + (0.6 - n) * 0.9 > 0.92 || n < (p - 0.25) * 1.25) continue
      const light = 0.42 + (dx * 0.35 + dy * 0.85) / (radius * spread * 2) - (n - 0.55) * 0.7 + p * 0.18
      const seam = (BAYER[(y & 3) * 4 + (x & 3)] - 0.5) * 0.45
      set(left + x, top + y, ramp[clamp(Math.floor(clamp(light) * 4 + seam), 0, 3)])
    }
  }
}

export function drawCapsuleSmoke() {
  const width = Math.max(...PUFFS.map(({ radius, frames }) => radius * 2 * frames))
  const { set, ...picture } = sheet(width, PUFFS.reduce((sum, { radius }) => sum + radius * 2, 0))
  let top = 0
  for (const puff of PUFFS) {
    for (let frame = 0; frame < puff.frames; frame++) drawPuff(set, frame * puff.radius * 2, top, puff, frame / (puff.frames - 1))
    top += puff.radius * 2
  }
  return picture
}
