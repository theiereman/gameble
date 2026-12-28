import { departures, fizz, speck } from "./duel_arena_crumble"
import { between, ICE, pick, type Colour } from "./duel_arena_palette"
import type { PixelLayer } from "./duel_arena_pixels"

export const SHATTER_MS = 1150
export const SHATTERED = "arena--shattered"

const STEPS = 40
const DUST_SHARE = 0.004

// A lost board goes the way a destroyed card does, block by block over the whole screen, and leaves the ground.
export function shatter(layer: PixelLayer, ground: Colour, after: () => void): void {
  const { width, height } = layer.size()
  const when = departures(width, height)
  let shown = -1
  const dust = (at: number) =>
    layer.throw({
      x: at % width,
      y: Math.floor(at / width),
      vx: between(-50, 50),
      vy: between(-90, 6),
      drag: 1.2,
      gravity: 150,
      ...speck(),
      colour: pick([ICE[0], ICE[1], ICE[2], ICE[2]]),
      life: between(420, 900),
    })
  layer.show(SHATTER_MS, (progress) => {
    const step = Math.floor(progress ** 1.1 * STEPS) / STEPS
    const sheds = step !== shown
    shown = step
    layer.underlay((at) => {
      const left = when[at] - step
      if (left > 0) return left > 0.1 ? 0 : fizz(left)
      if (sheds && left > -0.03 && Math.random() < DUST_SHARE) dust(at)
      return ground
    })
  })
  layer.move(when, SHATTER_MS, () => {}, { after })
}
