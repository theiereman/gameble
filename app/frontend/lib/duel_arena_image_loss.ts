import { between, clamp, easeOut, noise, pick, SNOW, type Colour } from "./duel_arena_palette"
import type { PixelLayer } from "./duel_arena_pixels"

export type Loss = { towards: 1 | -1; ms: number; slip: number; force: number }

const SNOW_WIDTH = 172
const BAR_HEIGHT = 22
const BEAT_MS = 32

type SyncFilter = { set: (scale: number, split: number) => void; clear: () => void }

// A card's image losing sync, like an old tube's: it slips in the direction of the blow, each line its own way, the
// black bar between two images shows at the edge, then it settles.
export function loseImage(card: HTMLElement, tube: HTMLElement, layer: PixelLayer, loss: Loss): void {
  const { towards, ms, slip, force } = loss
  const reel = tube.querySelector<HTMLElement>(".arena-tube__reel")!
  const bar = tube.querySelector<HTMLElement>(".arena-tube__bar")!
  const lines = tube.querySelector<HTMLElement>(".arena-tube__lines")!
  const frames = [frameOf(card), frameOf(card)]
  reel.prepend(...frames)
  card.append(tube)
  card.classList.add("arena-card--lost")
  const sync = syncFilter(card, reel, layer.scale)
  const tall = Math.round(layer.slot.height * 2)
  const snow = snowOn(tube.querySelector<HTMLCanvasElement>(".arena-tube__snow"), tall)
  const px = (value: number) => `${(value * layer.scale).toFixed(1)}px`
  let beat = -1
  layer.move(
    tube,
    ms,
    (p) => {
      const offset = slip * slipped(p)
      const edge = towards < 0 ? tall - offset : offset - BAR_HEIGHT
      frames[0].style.translate = `0 ${px(towards * offset)}`
      frames[1].style.translate = `0 ${px(towards * (offset - tall - BAR_HEIGHT))}`
      bar.style.translate = `0 ${px(edge)}`
      lines.style.opacity = (0.8 * force * (1 - p * p)).toFixed(2)
      const glow = 1 + 0.35 * force * (1 - p) ** 3 + (p < 0.12 ? 0.5 * force : 0)
      for (const frame of frames) frame.style.filter = `brightness(${glow.toFixed(2)})`
      const now = Math.floor((p * ms) / BEAT_MS)
      if (now === beat) return
      beat = now
      sync.set(38 * force * (1 - p) ** 1.5, Math.round(3 * force * (1 - p) ** 1.2))
      snow(p, offset > 1 ? edge + BAR_HEIGHT / 2 : null, force, beat)
    },
    {
      clean: () => {
        tube.remove()
        sync.clear()
        if (!card.querySelector(".arena-tube")) card.classList.remove("arena-card--lost")
      },
    },
  )
}

function slipped(p: number): number {
  if (p >= 1) return 0
  if (p < 0.14) return 0.55 + 0.45 * easeOut(p / 0.14)
  return Math.max(0, Math.cos((p - 0.14) * 7.5) * Math.exp(-3.4 * (p - 0.14)))
}

// A copy of the card as it is drawn: its cover is painted again, its controllers are left out.
function frameOf(card: HTMLElement): HTMLElement {
  const frame = card.cloneNode(true) as HTMLElement
  frame.querySelectorAll(".arena-tube").forEach((tube) => tube.remove())
  frame.classList.remove("arena-card--lost")
  frame.classList.add("arena-tube__frame")
  frame.querySelectorAll("[data-controller]").forEach((element) => element.removeAttribute("data-controller"))
  const drawn = card.querySelectorAll<HTMLCanvasElement>(".arena-card__canvas")
  frame.querySelectorAll<HTMLCanvasElement>(".arena-card__canvas").forEach((copy, index) => {
    if (drawn[index]?.width && drawn[index].height) copy.getContext?.("2d")?.drawImage(drawn[index], 0, 0)
  })
  return frame
}

function syncFilter(card: HTMLElement, reel: HTMLElement, scale: number): SyncFilter {
  const slot = card.closest<HTMLElement>(".arena-slot")
  const filter = slot && document.getElementById(`arena-sync-${slot.dataset.side}-${slot.dataset.slot}`)
  if (!filter) return { set: () => {}, clear: () => {} }
  const write = (selector: string, name: string, value: string) =>
    filter.querySelector(selector)?.setAttribute(name, value)
  reel.style.filter = `url("#${filter.id}")`
  return {
    set: (slip, split) => {
      write("feDisplacementMap", "scale", (slip * scale).toFixed(1))
      write('feOffset[result="red"]', "dx", String(-split * scale))
      write('feOffset[result="blue"]', "dx", String(split * scale))
      write("feTurbulence", "seed", String(1 + Math.floor(Math.random() * 900)))
    },
    clear: () => (reel.style.filter = ""),
  }
}

type Snow = (progress: number, bar: number | null, force: number, beat: number) => void

function snowOn(canvas: HTMLCanvasElement | null, tall: number): Snow {
  const context = canvas?.getContext?.("2d")
  if (!canvas || !context) return () => {}
  canvas.width = SNOW_WIDTH
  canvas.height = tall
  const image = context.createImageData(SNOW_WIDTH, tall)
  const pixels = new Uint32Array(image.data.buffer)
  return (progress, bar, force, beat) => {
    pixels.fill(0)
    const much = 0.26 * force * (1 - progress) ** 1.3
    const drift = Math.random() * 60
    for (let y = 0; y < tall; y++) {
      const near = bar === null ? 20 : Math.min(20, Math.abs(y - bar))
      const density =
        much * 2.6 * noise(y * 0.045 + drift, beat) ** 3 + 0.42 * force * (1 - near / 20) * (1 - progress * 0.6)
      snowLine(pixels, y * SNOW_WIDTH, density, Math.random() < much * 0.09)
    }
    context.putImageData(image, 0, 0)
  }
}

function snowLine(pixels: Uint32Array, start: number, density: number, torn: boolean): void {
  const run = (from: number, to: number, tone: Colour): void => {
    pixels.fill(tone, start + Math.floor(from), start + Math.floor(clamp(to, 0, SNOW_WIDTH)))
  }
  if (torn) return run(between(0, 90), between(100, SNOW_WIDTH), pick(SNOW.slice(0, 2)))
  for (let x = 0; x < SNOW_WIDTH;) {
    const long = 1 + Math.floor(Math.random() ** 2 * 5)
    if (Math.random() < density) run(x, x + long, pick(SNOW))
    x += long
  }
}
