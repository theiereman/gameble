import { placeSide } from "./duel_lanes_board"
import {
  BACK_MS,
  CLOSE_UP_MS,
  DASH_MS,
  DRAW_MS,
  DROP_MS,
  FLASH_MS,
  FRAME_MS,
  HEAVY_BLOW,
  SETTLE_MS,
  SHAKE_MS,
  SPARK_MS,
  WINDUP_MS,
  type StageSide,
} from "./duel_lanes_stage"

export type Effects = {
  reduced: boolean
  later: (delay: number, run: () => void) => void
  animate: (element: Element, frames: Keyframe[], options: KeyframeAnimationOptions) => Animation | null
}

export const SNAP = "cubic-bezier(.15,.7,.3,1)"
const RING_MS = 300
const WIND_PX = 8

export const all = (root: ParentNode, selector: string) => Array.from(root.querySelectorAll<HTMLElement>(selector))

export function show(effects: Effects, element: HTMLElement | null, duration: number): void {
  if (!element) return
  element.hidden = false
  effects.later(duration, () => (element.hidden = true))
}

const shifted = (x: number, y = 0): Keyframe => ({ translate: `${x}px ${y}px` })

function shake(effects: Effects, element: Element, distance: number, duration: number): void {
  const frames = [0, -distance, distance, -distance / 2, distance / 2, 0].map((x) => shifted(x))
  effects.animate(element, frames, { duration, easing: "steps(5)" })
}

export function settle(effects: Effects, table: HTMLElement): void {
  for (const card of all(table, "[data-side=mine][data-placed]")) {
    effects.animate(card, [{ scale: "1.1 .9" }, { scale: ".96 1.05" }, { scale: "1" }], {
      duration: SETTLE_MS,
      easing: "steps(3)",
    })
  }
}

export function drop(effects: Effects, card: HTMLElement): void {
  delete card.dataset.pending
  effects.animate(
    card,
    [
      { translate: "0 -90px", rotate: "-6deg" },
      { translate: "0 8px", rotate: "2deg", offset: 0.7 },
      { translate: "0 0", rotate: "0deg" },
    ],
    { duration: DROP_MS, easing: SNAP },
  )
}

export function land(effects: Effects, card: HTMLElement, field: Element): void {
  show(effects, card.querySelector(".lanes-card__flash"), FLASH_MS)
  effects.animate(field, [shifted(0), shifted(0, 3), shifted(0)], { duration: 100, easing: "steps(2)" })
}

export function frame(effects: Effects, lane: HTMLElement): void {
  const brackets = lane.querySelector<HTMLElement>(".lanes-lane__frame")!
  brackets.hidden = false
  if (!effects.reduced) effects.animate(brackets, [{ scale: "1.08" }, { scale: "1" }], { duration: FRAME_MS })
}

const centre = (element: Element) => {
  const box = element.getBoundingClientRect()
  return box.top + box.height / 2
}

// A side facing nobody runs through the strip to the other side's band.
function dashes(lane: HTMLElement, side: StageSide): { card: HTMLElement; wind: number; reach: number }[] {
  const cards = all(lane, `[data-side=${side}]`)
  const foe = side === "mine" ? "theirs" : "mine"
  const facing = lane.querySelector(`[data-side=${foe}]`) !== null
  const goal = centre(
    facing ? lane.querySelector("[data-stage-after]:not([hidden])")! : lane.querySelector(`.lanes-lane__side--${foe}`)!,
  )
  const wind = side === "mine" ? WIND_PX : -WIND_PX
  return cards.map((card) => {
    const box = card.getBoundingClientRect()
    const edge = side === "mine" ? box.top : box.bottom
    return { card, wind, reach: goal - (facing ? edge : centre(card)) }
  })
}

export function charger(effects: Effects) {
  const moving: Animation[] = []
  const move = (card: Element, from: number, to: number, duration: number, easing: string) => {
    const animation = effects.animate(card, [shifted(0, from), shifted(0, to)], {
      duration,
      easing,
      fill: "forwards",
    })
    if (animation) moving.push(animation)
  }
  const reaches = new Map<HTMLElement, { card: HTMLElement; wind: number; reach: number }[]>()
  return {
    windup(lane: HTMLElement) {
      const cards = [...dashes(lane, "mine"), ...dashes(lane, "theirs")]
      reaches.set(lane, cards)
      for (const { card, wind } of cards) move(card, 0, wind, WINDUP_MS, "ease-out")
    },
    dash(lane: HTMLElement) {
      for (const { card, wind, reach } of reaches.get(lane)!)
        move(card, wind, reach, DASH_MS, "cubic-bezier(.6,0,.9,.4)")
    },
    back(lane: HTMLElement) {
      moving.splice(0).forEach((animation) => animation.cancel())
      for (const { card, reach } of reaches.get(lane)!) {
        effects.animate(card, [shifted(0, reach), shifted(0, 0)], { duration: BACK_MS, easing: SNAP })
      }
    },
  }
}

export function hit(
  effects: Effects,
  lane: HTMLElement,
  field: Element,
  flash: HTMLElement,
  dealt: { mine: number; theirs: number },
): void {
  const blow = Math.max(dealt.mine, dealt.theirs)
  const ring = lane.querySelector<HTMLElement>(".lanes-lane__ring")!
  ring.classList.toggle("is-quiet", blow === 0)
  show(effects, ring, RING_MS)
  effects.animate(ring, [{ scale: ".2" }, { scale: "2.5" }], { duration: RING_MS, easing: "steps(4)" })
  if (blow === 0) {
    show(effects, lane.querySelector(".lanes-lane__dust"), RING_MS)
    shake(effects, lane, 6, 200)
    return
  }
  const struck = [dealt.mine > 0 ? "theirs" : null, dealt.theirs > 0 ? "mine" : null]
  for (const side of struck) {
    if (!side) continue
    for (const card of all(lane, `[data-side=${side}]`))
      show(effects, card.querySelector(".lanes-card__flash"), FLASH_MS)
  }
  flash.classList.toggle("is-heavy", blow >= HEAVY_BLOW)
  show(effects, flash, FLASH_MS)
  shake(effects, field, blow >= HEAVY_BLOW ? 10 : 6, SHAKE_MS)
}

export function spark(effects: Effects, element: HTMLElement, from: Element, to: Element): void {
  const start = from.getBoundingClientRect()
  const end = to.getBoundingClientRect()
  const at = (box: DOMRect): Keyframe => shifted(box.left + box.width / 2, box.top + box.height / 2)
  show(effects, element, SPARK_MS)
  effects.animate(element, [at(start), at(end)], { duration: SPARK_MS, easing: "steps(5)" })
}

export function wear(table: HTMLElement): void {
  for (const card of all(table, ".lanes-card")) {
    const after = card.querySelector<HTMLTemplateElement>(":scope > template")
    const worn = after?.content.querySelector(".card__duel-value--defence")
    if (worn) card.querySelector(".card__duel-value--defence")!.replaceWith(worn.cloneNode(true))
    if (card.hasAttribute("data-out")) card.classList.add("is-out")
  }
}

export function leave(effects: Effects, table: HTMLElement): void {
  for (const side of all(table, ".lanes-lane__side")) {
    const cards = Array.from(side.children) as HTMLElement[]
    const staying = cards.filter((card) => !card.hasAttribute("data-out"))
    if (staying.length === cards.length) continue
    const from = staying.map((card) => card.getBoundingClientRect().left)
    cards.filter((card) => card.hasAttribute("data-out")).forEach((card) => card.remove())
    placeSide(staying)
    if (effects.reduced) continue
    staying.forEach((card, index) => {
      const moved = from[index] - card.getBoundingClientRect().left
      effects.animate(card, [shifted(moved), shifted(0)], { duration: CLOSE_UP_MS, easing: "steps(2)" })
    })
  }
}

export function draw(effects: Effects, place: HTMLElement): void {
  delete place.dataset.stageHeld
  if (!effects.reduced) effects.animate(place, [shifted(0, 24), shifted(0)], { duration: DRAW_MS, easing: SNAP })
}
