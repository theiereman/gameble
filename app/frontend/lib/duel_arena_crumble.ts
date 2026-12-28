import { between, ICE, INK, pick, type Colour } from "./duel_arena_palette"
import type { PixelLayer } from "./duel_arena_pixels"

const WIDTH = 196
const HEIGHT = 282
const STEPS = 40
const MARGIN = 12
const RANKS = 4096

export const CRUMBLE_MS = 680

type GrainSheet = { when: Float32Array; url: string }

let sheet: GrainSheet | null = null

// Which block of a card leaves when, and the mask that shows what is left of it at each step.
export function grainSheet(canvas: HTMLCanvasElement | null): GrainSheet | null {
  const context = sheet ? null : canvas?.getContext?.("2d")
  if (sheet || !canvas || !context) return sheet
  const when = departures(WIDTH, HEIGHT)
  canvas.width = WIDTH
  canvas.height = HEIGHT * STEPS
  const image = context.createImageData(WIDTH, HEIGHT * STEPS)
  const pixels = new Uint32Array(image.data.buffer)
  for (let step = 0; step < STEPS; step++)
    for (let at = 0; at < when.length; at++)
      if (when[at] >= step / (STEPS - 1)) pixels[step * WIDTH * HEIGHT + at] = 0xffffffff
  context.putImageData(image, 0, 0)
  sheet = { when, url: canvas.toDataURL() }
  new Image().src = sheet.url
  return sheet
}

// When each pixel leaves, from 0 to 1, in blocks of three sizes and at an even pace.
export function departures(width: number, height: number): Float32Array {
  const roll = (seed: number) => {
    const value = Math.sin(seed * 127.1 + 11.7) * 43758.5453
    return value - Math.floor(value)
  }
  const when = new Float32Array(width * height)
  for (let y = 0; y < height; y++)
    for (let x = 0; x < width; x++) {
      const big = Math.floor(y / 12) * 40 + Math.floor(x / 20)
      const middling = Math.floor(y / 6) * 80 + Math.floor(x / 10) + 5000
      const small = Math.floor(y / 3) * 160 + Math.floor(x / 5) + 30000
      const own = roll(big) < 0.16 ? big : roll(middling) < 0.42 ? middling : small
      when[y * width + x] = 0.5 * roll(big + 900) + 0.5 * roll(own + 1700)
    }
  return evened(when)
}

function evened(when: Float32Array): Float32Array {
  const rankOf = (value: number) => Math.min(RANKS - 1, Math.floor(value * RANKS))
  const before = new Uint32Array(RANKS + 1)
  for (const value of when) before[rankOf(value) + 1]++
  for (let rank = 0; rank < RANKS; rank++) before[rank + 1] += before[rank]
  return when.map((value) => before[rankOf(value)] / when.length)
}

// A destroyed card goes block by block: each fizzes in fine grain, whitens for an instant, then leaves as dust.
export function crumble(card: HTMLElement, grit: HTMLCanvasElement, layer: PixelLayer, rim: Colour): void {
  const grain = sheet
  const context = grit.getContext?.("2d")
  if (!grain || !context) return
  grit.width = WIDTH
  grit.height = HEIGHT
  card.after(grit)
  card.classList.add("arena-slot__card--crumbling")
  const centre = layer.centre(card)
  const { width, height } = card.getBoundingClientRect()
  Object.assign(card.style, {
    maskImage: `url(${grain.url})`,
    maskRepeat: "no-repeat",
    maskSize: `${width}px ${height * STEPS}px`,
  })
  const image = context.createImageData(WIDTH, HEIGHT)
  const pixels = new Uint32Array(image.data.buffer)
  let shown = -1
  const dust = (x: number, y: number) =>
    layer.throw({
      x: centre.x + (x - WIDTH / 2) / 2,
      y: centre.y + (y - HEIGHT / 2) / 2,
      vx: between(-34, 34),
      vy: between(-70, 6),
      drag: 1.2,
      gravity: 130,
      ...speck(),
      colour: pick([ICE[0], ICE[1], ICE[2], ICE[2], rim]),
      life: between(420, 900),
    })
  layer.move(
    card,
    CRUMBLE_MS,
    (progress) => {
      const step = Math.min(STEPS - 1, Math.floor(progress ** 1.1 * STEPS))
      if (step === shown) return
      shown = step
      card.style.maskPosition = `0 ${-step * height}px`
      pixels.fill(0)
      for (let y = MARGIN; y < HEIGHT - MARGIN; y++)
        for (let x = MARGIN; x < WIDTH - MARGIN; x++) {
          const at = y * WIDTH + x
          const left = grain.when[at] - step / (STEPS - 1)
          if (left > 0.1 || left < -0.03) continue
          if (left >= 0) pixels[at] = fizz(left)
          else if (Math.random() < 0.013) dust(x, y)
        }
      context.putImageData(image, 0, 0)
    },
    {
      clean: () => {
        grit.remove()
        card.classList.remove("arena-slot__card--crumbling")
        for (const name of ["mask-image", "mask-repeat", "mask-size", "mask-position"]) card.style.removeProperty(name)
      },
    },
  )
}

export function speck(): { width: number; height: number } {
  const roll = Math.random()
  const size = roll < 0.78 ? 1 : roll < 0.97 ? 2 : 3
  return { width: size, height: size }
}

const NOTHING = 0

export function fizz(left: number): Colour {
  const roll = Math.random()
  if (left < 0.012) return roll < 0.8 ? ICE[0] : ICE[1]
  if (left < 0.05)
    return roll < 0.16
      ? ICE[0]
      : roll < 0.32
        ? ICE[1]
        : roll < 0.5
          ? ICE[2]
          : roll < 0.6
            ? ICE[3]
            : roll < 0.72
              ? INK
              : NOTHING
  if (roll >= (0.1 - left) * 5) return NOTHING
  return roll < 0.06 ? ICE[1] : ICE[3]
}
