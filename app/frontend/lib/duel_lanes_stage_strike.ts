import { centreOf, type Point } from "./duel_lanes_particles"
import {
  BACK_MS,
  DASH_MS,
  FLASH_MS,
  FRAME_MS,
  HEAVY_BLOW,
  SCREEN_FLASH_MS,
  SHAKE_MS,
  SPARK_MS,
  WINDUP_MS,
  type StageSide,
} from "./duel_lanes_stage"
import { all, flare, shake, shifted, show, SNAP, type Effects } from "./duel_lanes_stage_effects"

const RING_MS = 300
const WIND_PX = 8
const GHOST_PEAKS = [0.6, 0.4, 0.22]
const GHOST_LAG_MS = 22
const TRAIL_LAG_MS = 28
const PATH_SAMPLES = 12
const BAR_SHAKE_PX = 4
const SQUASHED = "1.06 .92"
const STRETCHED = "1.05 .95"

const sideColour = (side: StageSide) => `--color-lanes-${side}`

export function frame(effects: Effects, lane: HTMLElement): void {
  const brackets = lane.querySelector<HTMLElement>(".lanes-lane__frame")!
  brackets.hidden = false
  effects.animate(
    brackets,
    [
      { scale: "1.15", opacity: 0 },
      { scale: "1", opacity: 1 },
    ],
    { duration: FRAME_MS, easing: SNAP },
  )
}

export function unframe(effects: Effects, lane: HTMLElement): void {
  const brackets = lane.querySelector<HTMLElement>(".lanes-lane__frame")!
  if (effects.reduced) return void (brackets.hidden = true)
  effects.animate(brackets, [{ opacity: 1 }, { opacity: 0 }], { duration: FRAME_MS, fill: "forwards" })
  effects.later(FRAME_MS, () => (brackets.hidden = true))
}

type Charge = { card: HTMLElement; wind: number; reach: number }

// A side facing nobody runs through the strip to the other side's band.
function charges(lane: HTMLElement, side: StageSide): Charge[] {
  const cards = all(lane, `.lanes-card[data-side=${side}]`)
  const foe = side === "mine" ? "theirs" : "mine"
  const facing = lane.querySelector(`.lanes-card[data-side=${foe}]`) !== null
  const goal = centreOf(
    facing ? lane.querySelector("[data-stage-after]:not([hidden])")! : lane.querySelector(`.lanes-lane__side--${foe}`)!,
  ).y
  const wind = side === "mine" ? WIND_PX : -WIND_PX
  return cards.map((card) => {
    const box = card.getBoundingClientRect()
    const edge = side === "mine" ? box.top : box.bottom
    return { card, wind, reach: goal - (facing ? edge : box.top + box.height / 2) }
  })
}

function trail(effects: Effects, charging: Charge[], layer: HTMLElement, ghost: HTMLElement): void {
  const boxes = charging.map(({ card }) => card.getBoundingClientRect())
  charging.forEach(({ wind, reach }, index) => {
    const box = boxes[index]
    GHOST_PEAKS.forEach((peak, lag) => {
      const image = ghost.cloneNode() as HTMLElement
      image.hidden = false
      Object.assign(image.style, {
        left: `${box.left}px`,
        top: `${box.top}px`,
        width: `${box.width}px`,
        height: `${box.height}px`,
      })
      layer.append(image)
      const delay = (lag + 1) * GHOST_LAG_MS
      effects.animate(
        image,
        [
          { ...shifted(0), opacity: peak },
          { ...shifted(0, reach - wind), opacity: peak },
        ],
        { delay, duration: DASH_MS, easing: "cubic-bezier(.6,0,.9,.4)", fill: "backwards" },
      )
      effects.later(delay + DASH_MS, () => image.remove())
    })
  })
}

export function charger(effects: Effects, layer: HTMLElement) {
  const ghost = layer.querySelector<HTMLElement>(".lanes-stage__ghost")!
  const moving: Animation[] = []
  const move = (card: Element, from: Keyframe, to: Keyframe, duration: number, easing: string) => {
    const animation = effects.animate(card, [from, to], { duration, easing, fill: "forwards" })
    if (animation) moving.push(animation)
  }
  const pose = (y: number, scale: string): Keyframe => ({ ...shifted(0, y), scale })
  const charging = new Map<HTMLElement, Charge[]>()
  return {
    windup(lane: HTMLElement) {
      const cards = [...charges(lane, "mine"), ...charges(lane, "theirs")]
      charging.set(lane, cards)
      for (const { card, wind } of cards) move(card, pose(0, "1"), pose(wind, SQUASHED), WINDUP_MS, "ease-out")
    },
    dash(lane: HTMLElement) {
      const cards = charging.get(lane)!
      trail(effects, cards, layer, ghost)
      for (const { card, wind, reach } of cards)
        move(card, pose(wind, SQUASHED), pose(reach, STRETCHED), DASH_MS, "cubic-bezier(.6,0,.9,.4)")
    },
    back(lane: HTMLElement) {
      for (const { card, reach } of charging.get(lane)!)
        effects.animate(card, [pose(reach, STRETCHED), pose(0, "1")], { duration: BACK_MS, easing: SNAP })
      moving.splice(0).forEach((animation) => animation.cancel())
    },
  }
}

function ripple(effects: Effects, ring: HTMLElement, size: number): void {
  show(effects, ring, RING_MS)
  effects.animate(
    ring,
    [
      { rotate: "45deg", scale: ".4", opacity: 1 },
      { rotate: "45deg", scale: String(size * 0.7), opacity: 0.9, offset: 0.55 },
      { rotate: "45deg", scale: String(size), opacity: 0 },
    ],
    { duration: RING_MS, easing: "ease-out" },
  )
}

export function hit(
  effects: Effects,
  lane: HTMLElement,
  field: Element,
  flash: HTMLElement,
  dealt: { mine: number; theirs: number },
): void {
  const blow = Math.max(dealt.mine, dealt.theirs)
  const impact: Point = centreOf(lane.querySelector("[data-stage-after]")!)
  const ring = lane.querySelector<HTMLElement>(".lanes-lane__ring")!
  ring.classList.toggle("is-quiet", blow === 0)
  ripple(effects, ring, blow === 0 ? 3 : 5)
  if (blow === 0) {
    effects.burst(impact, {
      count: 24,
      colours: ["--color-muted", "--color-text"],
      speed: [80, 300],
      life: [0.3, 0.7],
      lift: 120,
      gravity: 700,
    })
    shake(effects, lane, 6, 260)
    return
  }
  const scoring = (["mine", "theirs"] as const).filter((side) => dealt[side] > 0)
  for (const side of scoring) {
    const struck = side === "mine" ? "theirs" : "mine"
    for (const card of all(lane, `.lanes-card[data-side=${struck}]`))
      flare(effects, card.querySelector(".lanes-card__flash"), 1, FLASH_MS)
  }
  const heavy = blow >= HEAVY_BLOW
  effects.burst(impact, {
    count: Math.min(heavy ? 90 : 60, 16 + 3 * (dealt.mine + dealt.theirs)),
    colours: ["--color-text-max", ...scoring.map(sideColour)],
    speed: heavy ? [200, 720] : [140, 520],
    life: [0.4, 0.9],
    lift: 220,
  })
  flare(effects, flash, heavy ? 0.5 : 0.3, SCREEN_FLASH_MS)
  shake(effects, field, heavy ? 10 : 6, SHAKE_MS)
}

// The first square leads; the others follow it along the same curve.
export function spark(effects: Effects, squares: HTMLElement[], from: Element, to: Element): void {
  const start = centreOf(from)
  const end = centreOf(to)
  const bend = { x: (start.x + end.x) / 2 + 60, y: (start.y + end.y) / 2 - 30 }
  const along = (a: number, b: number, c: number, t: number) => (1 - t) ** 2 * a + 2 * (1 - t) * t * b + t ** 2 * c
  const path = Array.from({ length: PATH_SAMPLES + 1 }, (_, index) => {
    const t = index / PATH_SAMPLES
    return shifted(along(start.x, bend.x, end.x, t), along(start.y, bend.y, end.y, t))
  })
  squares.forEach((square, index) => {
    const delay = index * TRAIL_LAG_MS
    show(effects, square, SPARK_MS + delay)
    effects.animate(square, path, { delay, duration: SPARK_MS, easing: "ease-in", fill: "backwards" })
  })
}

// The bar takes the blow as the spark reaches it.
export function strikeBar(effects: Effects, bar: Element, end: Element, field: Element, side: StageSide): void {
  effects.burst(centreOf(end), {
    count: 16,
    colours: ["--color-text-max", sideColour(side)],
    speed: [120, 420],
    life: [0.35, 0.7],
    lift: 200,
  })
  effects.animate(
    bar,
    [
      { scale: "1 1", filter: "brightness(2.2)" },
      { scale: "1.03 2.4", filter: "brightness(2)", offset: 0.25 },
      { scale: ".99 .75", filter: "brightness(1.2)", offset: 0.5 },
      { scale: "1.01 1.35", filter: "brightness(1.5)", offset: 0.75 },
      { scale: "1 1", filter: "brightness(1)" },
    ],
    { duration: 280, easing: "ease-in-out" },
  )
  shake(effects, field, BAR_SHAKE_PX, 200)
}
