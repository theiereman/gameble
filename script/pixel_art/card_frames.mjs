// The card's cartridge frames, PNGs at 1 art pixel per unit: a moulded shell in the rarity's colour with a flat, clipped
// top, a spine on the left that holds the family and rarity icons, and a transparent window for the card's body. The
// higher the tier, the richer the spine and the top. Two drawings: "large" (80 × 120) and "small" (56 × 84), each with
// a 2-pixel outline around it.
const OUTLINE = "#06090d"
const WELL = "#0b1015"
const INLAY = "#2a1a04"
const WHITE = "#ffffff"
const STONES = ["#ff9ad5", "#c9a6ff", "#9ac8ff", "#9affe0", "#d8ff9a", "#fff09a", "#ffc49a"]
const EDGE = 2

const LAYOUTS = {
  large: {
    width: 80,
    height: 120,
    window: { left: 15, top: 10, right: 76, bottom: 116 },
    clip: [[1, 4], [2, 3], [3, 2], [5, 1]],
    well: { x: 2, y: 103, size: 11 },
    ornament: { 3: 2, 4: 3, 5: 3 },
    notches: [48, 49, 50, 76, 77, 78],
  },
  small: {
    width: 56,
    height: 84,
    window: { left: 10, top: 6, right: 53, bottom: 81 },
    clip: [[1, 3], [2, 2], [3, 1]],
    well: { x: 1, y: 72, size: 7 },
    ornament: { 4: 2, 5: 2 },
    notches: [],
  },
}

export const FRAME_LAYOUTS = Object.keys(LAYOUTS)
export const FAMILY_WELL_SIZE = 13

const channels = (colour) => [1, 3, 5].map((at) => parseInt(colour.slice(at, at + 2), 16))
const mix = (a, b, share) => {
  const to = channels(b)
  return `#${channels(a).map((value, i) => Math.round(value + (to[i] - value) * share).toString(16).padStart(2, "0")).join("")}`
}

function palette({ b, h, l }) {
  return { rarity: b, hi: h, lo: l, base: mix(b, l, 0.18), mid: mix(b, l, 0.45), lit: mix(b, h, 0.5), deep: mix(l, OUTLINE, 0.5) }
}

const DIAMOND = (radius) => Array.from({ length: 2 * radius + 1 }, (_, i) => [i - radius, radius - Math.abs(i - radius)])

function painter() {
  const pixels = new Map()
  const dot = (x, y, colour) => pixels.set(`${x},${y}`, colour)
  const box = (x0, y0, x1, y1, colour) => {
    for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) dot(x, y, colour)
  }
  const row = (x0, x1, y, colour) => box(x0, y, x1, y, colour)
  const column = (x, y0, y1, colour) => box(x, y0, x, y1, colour)
  const icon = (x0, y0, { grid, legend }) =>
    grid.forEach((line, y) => [...line].forEach((key, x) => key !== "." && dot(x0 + x, y0 + y, legend[key])))
  return { pixels, dot, box, row, column, icon }
}

// A sunken square for an icon, its corners cut from the second tier up.
function well({ dot, box, row, column }, x, y, size, tier, tones) {
  const right = x + size - 1, bottom = y + size - 1
  box(x, y, right, bottom, WELL)
  row(x, right, y, tones.deep)
  column(x, y, bottom, tones.deep)
  row(x, right, bottom, tones.lit)
  column(right, y + 1, bottom, tones.lit)
  if (tier >= 2) for (const [cx, cy] of [[x, y], [right, y], [x, bottom], [right, bottom]]) dot(cx, cy, tones.base)
}

function cross({ dot }, x, y, tones, centre = tones.rarity) {
  for (const [dx, dy] of [[0, -1], [-1, 0], [1, 0], [0, 1]]) dot(x + dx, y + dy, tones.rarity)
  dot(x, y, centre)
  dot(x, y - 1, tones.hi)
  dot(x - 1, y, tones.hi)
}

function crystal({ dot }, x, y, radius, { body, light, shade }) {
  for (const [dy, half] of DIAMOND(radius)) {
    for (let dx = -half; dx <= half; dx++) dot(x + dx, y + dy, dx + dy < -1 ? light : dx + dy > 1 ? shade : body)
  }
}

function stone(paint, x, y, radius, colour) {
  for (const [dy, half] of DIAMOND(radius + 1)) paint.row(x - half, x + half, y + dy, INLAY)
  crystal(paint, x, y, radius, { body: colour, light: mix(colour, WHITE, 0.6), shade: mix(colour, OUTLINE, 0.35) })
}

function ridges({ row }, x0, x1, y0, y1, tones) {
  for (let y = y0; y < y1; y += 3) {
    row(x0, x1, y, tones.hi)
    row(x0, x1, y + 1, tones.lo)
  }
}

function seam({ row }, x0, x1, y, dark, light) {
  row(x0, x1, y, dark)
  row(x0, x1, y + 1, light)
}

function panel({ box, row, column }, x0, y0, x1, y1, fill, light, edge = fill) {
  box(x0, y0, x1, y1, fill)
  column(x0, y0, y1, edge)
  row(x0, x1, y0, edge)
  row(x0, x1, y1, light)
  column(x1, y0 + 1, y1, light)
}

const SPINES = {
  large: {
    1({ column }, tones) {
      column(7, 34, 92, tones.lo)
      column(8, 34, 92, tones.lit)
    },
    2(paint, tones) {
      for (const y of [30, 95]) seam(paint, 2, 12, y, tones.lo, tones.lit)
      ridges(paint, 3, 11, 47, 80, tones)
    },
    3(paint, tones) {
      for (const y of [28, 97]) seam(paint, 1, 13, y, tones.deep, tones.hi)
      ridges(paint, 3, 11, 34, 50, tones)
      ridges(paint, 3, 11, 78, 94, tones)
      panel(paint, 3, 53, 11, 74, tones.deep, tones.lit)
      for (const y of [57, 63, 69]) cross(paint, 7, y, tones)
    },
    4(paint, tones) {
      const { dot, box, row, column } = paint
      for (const y of [27, 98]) seam(paint, 1, 13, y, tones.deep, tones.hi)
      ridges(paint, 3, 11, 31, 39, tones)
      ridges(paint, 3, 11, 89, 97, tones)
      panel(paint, 2, 41, 12, 86, tones.deep, tones.lit, OUTLINE)
      for (const x of [4, 10]) column(x, 43, 84, tones.mid)
      for (const y of [49, 63, 77]) {
        row(4, 10, y, tones.mid)
        crystal(paint, 7, y, 3, { body: tones.rarity, light: tones.hi, shade: tones.mid })
        dot(6, y - 1, WHITE)
      }
      for (const y of [56, 70]) {
        box(6, y - 1, 8, y + 1, tones.mid)
        dot(7, y, tones.hi)
      }
    },
    5(paint, tones) {
      for (const y of [27, 98]) seam(paint, 1, 13, y, tones.deep, WHITE)
      panel(paint, 2, 32, 12, 93, INLAY, tones.hi, OUTLINE)
      paint.column(7, 35, 90, tones.rarity)
      paint.row(6, 8, 35, tones.hi)
      paint.row(6, 8, 90, tones.mid)
      stone(paint, 7, 47, 3, STONES[0])
      stone(paint, 7, 63, 3, STONES[2])
      stone(paint, 7, 79, 3, STONES[3])
    },
  },
  small: {
    1({ column }, tones) {
      column(4, 12, 64, tones.lo)
      column(5, 12, 64, tones.lit)
    },
    2(paint, tones) {
      for (const y of [11, 66]) seam(paint, 1, 7, y, tones.lo, tones.lit)
      ridges(paint, 2, 6, 24, 54, tones)
    },
    3(paint, tones) {
      for (const y of [10, 67]) seam(paint, 1, 7, y, tones.deep, tones.hi)
      ridges(paint, 2, 6, 15, 27, tones)
      ridges(paint, 2, 6, 53, 65, tones)
      panel(paint, 1, 29, 7, 49, tones.deep, tones.lit)
      for (const y of [33, 39, 45]) cross(paint, 4, y, tones)
    },
    4(paint, tones) {
      for (const y of [10, 67]) seam(paint, 1, 7, y, tones.deep, tones.hi)
      ridges(paint, 2, 6, 14, 20, tones)
      ridges(paint, 2, 6, 60, 66, tones)
      panel(paint, 1, 22, 7, 57, tones.deep, tones.lit, OUTLINE)
      paint.column(4, 24, 55, tones.mid)
      for (const y of [29, 39, 50]) {
        crystal(paint, 4, y, 2, { body: tones.rarity, light: tones.hi, shade: tones.mid })
        paint.dot(3, y, WHITE)
      }
    },
    5(paint, tones) {
      for (const y of [10, 67]) seam(paint, 1, 7, y, tones.deep, WHITE)
      panel(paint, 1, 14, 7, 64, INLAY, tones.hi, OUTLINE)
      paint.column(4, 16, 62, tones.rarity)
      stone(paint, 4, 26, 2, STONES[0])
      stone(paint, 4, 39, 2, STONES[2])
      stone(paint, 4, 52, 2, STONES[3])
    },
  },
}

// A stone set in the middle of the top, one half width per row.
function topStone({ dot, row, column }, middle, y0, halves, tones, ring, colour) {
  halves.forEach((half, k) => {
    for (const y of [y0 + k - 1, y0 + k, y0 + k + 1]) row(middle - half - 2, middle + half + 3, y, tones.deep)
  })
  halves.forEach((half, k) => {
    column(middle - half - 1, y0 + k - (k === 0 ? 1 : 0), y0 + k, ring.left)
    column(middle + half + 2, y0 + k - (k === 0 ? 1 : 0), y0 + k, tones.lo)
    if (k === 0) row(middle - half, middle + half + 1, y0 - 1, ring.top)
  })
  halves.forEach((half, k) => {
    for (let x = middle - half; x <= middle + half + 1; x++) dot(x, y0 + k, colour(x - middle - 0.5, k, halves.length))
  })
}

const crystalFace = (tones) => (dx, k) => {
  if (k === 1 && dx >= -3 && dx <= -1) return WHITE
  if (k === 0 || (dx < -1 && k < 4)) return tones.hi
  return dx > 1 && k > 2 ? tones.mid : tones.rarity
}

const iridescentFace = (dx, k, rows) => {
  const colour = STONES[Math.floor((dx + k + 8) / 1.8) % STONES.length]
  if (k === 0 || (k === 1 && dx < 0) || (k === 2 && dx < -2.5)) return mix(colour, WHITE, 0.45)
  return dx > 0 && k > rows * 0.55 ? mix(colour, OUTLINE, 0.3) : colour
}

function topInlay({ dot, column }, x0, x1, bottom, fill, light, top) {
  for (let x = x0; x <= x1; x++) {
    column(x, top(x) + 3, bottom, fill)
    dot(x, top(x) + 3, OUTLINE)
    dot(x, bottom, light)
  }
  column(x0, top(x0) + 3, bottom, OUTLINE)
  column(x1, top(x1) + 4, bottom, light)
}

function topRidges({ column }, starts, bottom, tones) {
  for (const x of starts) {
    column(x, 3, bottom, tones.hi)
    column(x + 1, 3, bottom, tones.lo)
  }
}

const every3 = (from, count) => Array.from({ length: count }, (_, i) => from + 3 * i)

const TOPS = {
  large: {
    1: (paint, tones) => seam(paint, 30, 49, 4, tones.lo, tones.lit),
    2(paint, tones) {
      topRidges(paint, [...every3(21, 4), ...every3(47, 4)], 7, tones)
      panel(paint, 35, 3, 45, 7, tones.deep, tones.lit)
    },
    3(paint, tones, top) {
      topRidges(paint, [...every3(13, 5), ...every3(52, 5)], 7, tones)
      topInlay(paint, 29, 50, 7, tones.deep, tones.lit, top)
      for (const x of [33, 39, 45]) cross(paint, x, 5, tones)
    },
    4(paint, tones, top) {
      topInlay(paint, 12, 67, 7, tones.deep, tones.lit, top)
      paint.row(14, 65, 5, tones.mid)
      for (const x of [18, 25, 54, 61]) cross(paint, x, 5, tones, WHITE)
      topStone(paint, 39, 1, [2, 3, 4, 3, 2, 1, 0], tones, { left: tones.hi, top: tones.hi }, crystalFace(tones))
    },
    5(paint, tones, top) {
      topInlay(paint, 12, 67, 7, INLAY, tones.lit, top)
      paint.row(15, 64, 5, tones.rarity)
      for (const x of [15, 64]) {
        paint.dot(x, 4, tones.hi)
        paint.dot(x, 6, tones.mid)
      }
      topStone(paint, 39, 1, [3, 4, 5, 4, 3, 2, 1], tones, { left: tones.lit, top: tones.rarity }, iridescentFace)
      paint.row(37, 38, 2, WHITE)
    },
  },
  small: {
    1: (paint, tones) => seam(paint, 21, 34, 2, tones.lo, tones.lit),
    2: (paint, tones) => topRidges(paint, [...every3(14, 4), ...every3(32, 4)], 4, tones),
    3(paint, tones) {
      topRidges(paint, [...every3(10, 3), ...every3(38, 3)], 4, tones)
      panel(paint, 20, 1, 35, 4, tones.deep, tones.lit)
      for (const x of [23, 27, 31]) paint.box(x, 2, x + 1, 3, tones.hi)
    },
    4(paint, tones) {
      panel(paint, 9, 1, 46, 4, tones.deep, tones.lit, OUTLINE)
      paint.row(11, 44, 3, tones.mid)
      topStone(paint, 27, 1, [2, 2, 1, 0], tones, { left: tones.hi, top: tones.hi }, crystalFace(tones))
    },
    5(paint, tones) {
      panel(paint, 9, 1, 46, 4, INLAY, tones.lit, OUTLINE)
      paint.row(11, 44, 3, tones.rarity)
      topStone(paint, 27, 1, [2, 3, 2, 1], tones, { left: tones.lit, top: tones.rarity }, iridescentFace)
    },
  },
}

function rivets({ dot, box }, tones) {
  for (const x of [5, 72]) {
    box(x, 4, x + 2, 6, tones.lo)
    box(x, 4, x + 1, 5, tones.lit)
    dot(x, 4, tones.hi)
  }
}

function shellPixels({ width, height, clip, notches }, tier) {
  const fromSide = (x) => Math.min(x, width - 1 - x)
  const top = (x) => clip.find(([limit]) => fromSide(x) < limit)?.[1] ?? 0
  const shell = new Set()
  for (let x = 0; x < width; x++) {
    const bottom = height - 1 - Math.max(0, 2 - fromSide(x))
    for (let y = top(x); y <= bottom; y++) shell.add(`${x},${y}`)
  }
  if (tier >= 3) for (const y of notches) for (const x of [0, width - 1]) shell.delete(`${x},${y}`)
  return { shell, top }
}

function moulding({ dot }, shell, top, tones) {
  for (const key of shell) {
    const [x, y] = key.split(",").map(Number)
    const open = (dx, dy) => !shell.has(`${x + dx},${y + dy}`)
    if (open(0, -1)) dot(x, y, tones.hi)
    else if (open(-1, 0)) dot(x, y, tones.lit)
    else if (open(0, 1) || open(1, 0)) dot(x, y, tones.lo)
    else dot(x, y, y < top(x) + 3 ? tones.rarity : tones.base)
  }
}

function windowRim({ row, column }, { left, top, right, bottom }, tones) {
  row(left - 1, right + 1, top - 1, tones.deep)
  column(left - 1, top - 1, bottom + 1, tones.deep)
  row(left, right + 1, bottom + 1, tones.lit)
  column(right + 1, top, bottom + 1, tones.lit)
}

function openWindow({ pixels, dot }, { left, top, right, bottom }, ornament, tones, tier) {
  const edge = tier === 3 ? tones.lo : tones.deep
  for (let y = top; y <= bottom; y++) {
    for (let x = left; x <= right; x++) {
      const reach = Math.min(x - left, right - x) + Math.min(y - top, bottom - y)
      if (reach >= ornament) pixels.delete(`${x},${y}`)
      else dot(x, y, reach < ornament - 1 ? tones.rarity : edge)
    }
  }
}

function outline({ dot }, shell) {
  for (const key of shell) {
    const [x, y] = key.split(",").map(Number)
    for (let reach = 1; reach <= EDGE; reach++) {
      for (const [ox, oy] of [[x + reach, y], [x - reach, y], [x, y + reach], [x, y - reach]]) {
        if (!shell.has(`${ox},${oy}`)) dot(ox, oy, OUTLINE)
      }
    }
  }
}

function image({ pixels }, width, height, edge = 0) {
  const rgba = Buffer.alloc((width + 2 * edge) * (height + 2 * edge) * 4)
  for (const [key, colour] of pixels) {
    const [x, y] = key.split(",").map(Number)
    rgba.set([...channels(colour), 255], ((y + edge) * (width + 2 * edge) + x + edge) * 4)
  }
  return { width: width + 2 * edge, height: height + 2 * edge, rgba }
}

export function cardFrame(layoutName, tier, rarity, rarityIcon) {
  const layout = LAYOUTS[layoutName]
  const tones = palette(rarity)
  const paint = painter()
  const { shell, top } = shellPixels(layout, tier)
  moulding(paint, shell, top, tones)
  windowRim(paint, layout.window, tones)
  well(paint, layout.well.x, layout.well.y, layout.well.size, tier, tones)
  const margin = (layout.well.size - rarityIcon.grid.length) / 2
  paint.icon(layout.well.x + margin, layout.well.y + margin, rarityIcon)
  SPINES[layoutName][tier](paint, tones)
  TOPS[layoutName][tier](paint, tones, top)
  if (layoutName === "large" && tier >= 3) rivets(paint, tones)
  if (layoutName === "large" && tier === 4) {
    for (let y = 24; y < 108; y += 8) {
      paint.dot(78, y, tones.hi)
      paint.dot(78, y + 1, tones.lo)
    }
  }
  openWindow(paint, layout.window, layout.ornament[tier] ?? 0, tones, tier)
  outline(paint, shell)
  return image(paint, layout.width, layout.height, EDGE)
}

export function familyWell(tier, rarity) {
  const paint = painter()
  well(paint, 0, 0, FAMILY_WELL_SIZE, tier, palette(rarity))
  return image(paint, FAMILY_WELL_SIZE, FAMILY_WELL_SIZE)
}
