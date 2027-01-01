import { formatNumber } from "./i18n"
import type { BoardEffects } from "./duel_arena_effects"
import { between, clamp, easeOut, GOLD, pick, spring } from "./duel_arena_palette"
import type { PixelLayer } from "./duel_arena_pixels"

const SWITCH_ON_MS = 330
const SPELLED_MS = 420
const TROPHY_FALLS_MS = 130
const COUNT_STEPS = 9
const COUNT_STEP_MS = 34
export const OPENING_MS = 1200

type Count = { paint: (progress: number) => void }

const part = (result: HTMLElement, name: string) => result.querySelector<HTMLElement>(`.arena-result__${name}`)

const signed = (value: number) => (value < 0 ? `−${Math.abs(value)}` : `+${value}`)

const restore = (element: HTMLElement | null, ...properties: string[]) =>
  properties.forEach((property) => element?.style.removeProperty(property))

// The result switches on like an old tube: a white line stretches, the window opens around it, the verdict spelled over the
// board takes its place, the trophy drops in, the verdict jitters and the rating counts to its new value.
export function openResult(result: HTMLElement, effects: BoardEffects): void {
  const { layer } = effects
  const frame = part(result, "window")
  if (!frame) return
  const [trophy, verdict] = [part(result, "trophy"), part(result, "verdict")]
  const count = ratingCount(result)
  const clean = () => {
    restore(trophy, "opacity", "translate")
    restore(verdict, "opacity", "translate", "filter")
    count.paint(1)
  }
  layer.move(result, OPENING_MS, () => {}, { clean })
  for (const element of [trophy, verdict]) element?.style.setProperty("opacity", "0")
  count.paint(0)
  const spoken = () => pronounce(layer, verdict, count)
  const spelled =
    !!verdict && [effects.defeat, effects.victory].some((ending) => ending.verdict.settle(verdict, SPELLED_MS, spoken))
  switchOn(layer, frame, part(result, "glow"), () => {
    restore(trophy, "opacity")
    if (!trophy) return spelled ? undefined : spoken()
    drop(layer, trophy, () => {
      effects.shake(3, 40, 220)
      sparkle(layer, trophy)
      effects.victory.rain()
      if (!spelled) spoken()
    })
  })
}

function switchOn(layer: PixelLayer, frame: HTMLElement, glow: HTMLElement | null, after: () => void): void {
  const clean = () => {
    restore(frame, "clip-path")
    restore(glow, "opacity")
  }
  layer.move(
    frame,
    SWITCH_ON_MS,
    (p) => {
      const across = 50 * (1 - easeOut(clamp(p / 0.36)))
      const down = p < 0.36 ? "calc(50% - 1px)" : `${(50 * (1 - easeOut(clamp((p - 0.36) / 0.64)))).toFixed(1)}%`
      frame.style.clipPath = `inset(${down} ${across.toFixed(1)}%)`
      if (glow) glow.style.opacity = p < 0.4 ? "1" : p < 0.55 ? "0.6" : p < 0.7 ? "0.3" : p < 0.85 ? "0.1" : "0"
    },
    { clean, after },
  )
}

function drop(layer: PixelLayer, trophy: HTMLElement, landed: () => void): void {
  const at = (y: number) => trophy.style.setProperty("translate", `0 ${Math.round(y)}px`)
  const after = () => {
    layer.move(trophy, 240, (p) => at(-5 * spring(p)))
    landed()
  }
  layer.move(trophy, TROPHY_FALLS_MS, (p) => at(-54 * (1 - p * p)), { after })
}

function sparkle(layer: PixelLayer, trophy: HTMLElement): void {
  const { x, y } = layer.centre(trophy)
  for (let i = 0; i < 30; i++) {
    const size = pick([1, 1, 2, 2, 3])
    layer.throw({
      x: x + between(-30, 30),
      y: y + between(-6, 14),
      vx: between(-110, 110),
      vy: -between(20, 190),
      gravity: 260,
      width: size,
      height: size,
      colour: pick(GOLD),
      life: between(420, 820),
    })
  }
}

function pronounce(layer: PixelLayer, verdict: HTMLElement | null, count: Count): void {
  restore(verdict, "opacity")
  if (verdict)
    layer.move(verdict, 200, (p) => {
      verdict.style.translate = `${p < 0.15 ? 8 : p < 0.3 ? -5 : p < 0.45 ? 3 : p < 0.6 ? -1 : 0}px 0`
      verdict.style.filter = `brightness(${p < 0.2 ? 2.2 : p < 0.4 ? 1.5 : p < 0.6 ? 1.2 : 1})`
    })
  layer.move(count, COUNT_STEPS * COUNT_STEP_MS, (p) => count.paint(Math.floor(p * COUNT_STEPS) / COUNT_STEPS))
}

function ratingCount(result: HTMLElement): Count {
  const now = part(result, "rating-now")
  const change = part(result, "rating-change")
  if (!now || !change) return { paint: () => {} }
  const [after, amount] = [Number(now.dataset.value), Number(change.dataset.value)]
  const delimiter = now.dataset.delimiter ?? ""
  return {
    paint: (progress) => {
      const counted = Math.round(amount * progress)
      now.textContent = formatNumber(after - amount + counted, delimiter)
      change.textContent = signed(counted)
    },
  }
}
