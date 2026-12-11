import { placeSide } from "./duel_lanes_board"
import type { Burst, Point } from "./duel_lanes_particles"
import { CLOSE_UP_MS, DRAW_MS, DROP_MS, FLASH_MS, SETTLE_MS, WEAR_MS } from "./duel_lanes_stage"

export type Effects = {
  reduced: boolean
  later: (delay: number, run: () => void) => void
  animate: (element: Element, frames: Keyframe[], options: KeyframeAnimationOptions) => Animation | null
  burst: (at: Point, burst: Burst) => void
}

export const SNAP = "cubic-bezier(.15,.7,.3,1)"
const THUD_MS = 180
const LEAVE_FADE_MS = 220
const DUST_OFFSET_PX = 30
const DUST: Omit<Burst, "angle"> = {
  count: 6,
  colours: ["--color-muted", "--color-text"],
  speed: [60, 220],
  life: [0.3, 0.6],
  gravity: 400,
}
// One beat of a shake: the share of the distance taken on each axis, before it decays.
const BEATS = [
  [0.9, -0.5],
  [-1, 0.6],
  [0.8, 0.7],
  [-0.9, -0.6],
  [0.7, -0.8],
  [-0.8, 0.5],
  [0.9, 0.3],
  [-0.7, -0.7],
  [0.8, 0.6],
]

export const all = (root: ParentNode, selector: string) => Array.from(root.querySelectorAll<HTMLElement>(selector))

export function show(effects: Effects, element: HTMLElement | null, duration: number): void {
  if (!element) return
  element.hidden = false
  effects.later(duration, () => (element.hidden = true))
}

export function flare(effects: Effects, element: HTMLElement | null, peak: number, duration: number): void {
  if (!element) return
  show(effects, element, duration)
  effects.animate(element, [{ opacity: peak }, { opacity: peak * 0.8, offset: 0.35 }, { opacity: 0 }], {
    duration,
    easing: "ease-out",
  })
}

export const shifted = (x: number, y = 0): Keyframe => ({ translate: `${x}px ${y}px` })

// Added onto whatever already moves the element, so that a second blow never cuts the first shake short.
export function shake(effects: Effects, element: Element, distance: number, duration: number): void {
  const beats = BEATS.map(([x, y], index) => {
    const decay = Math.pow(1 - (index + 1) / (BEATS.length + 1), 1.6)
    const turn = (index % 2 ? 0.7 : -0.7) * decay * Math.min(1, distance / 10)
    return {
      translate: `${(x * distance * decay).toFixed(1)}px ${(y * distance * decay).toFixed(1)}px`,
      rotate: `${turn.toFixed(2)}deg`,
    }
  })
  const still = { translate: "0px 0px", rotate: "0deg" }
  effects.animate(element, [still, ...beats, still], { duration, easing: "linear", composite: "add" })
}

export function settle(effects: Effects, table: HTMLElement): void {
  for (const card of all(table, "[data-side=mine][data-placed]")) {
    effects.animate(card, [{ scale: "1.1 .9" }, { scale: ".96 1.05" }, { scale: "1.01 .99" }, { scale: "1" }], {
      duration: SETTLE_MS,
      easing: "ease-in-out",
    })
  }
}

export function drop(effects: Effects, card: HTMLElement): void {
  delete card.dataset.pending
  effects.animate(
    card,
    [
      { translate: "0 -90px", rotate: "-6deg", opacity: 0 },
      { translate: "0 8px", rotate: "2deg", opacity: 1, offset: 0.7 },
      { translate: "0 0", rotate: "0deg", opacity: 1 },
    ],
    { duration: DROP_MS, easing: SNAP },
  )
}

export function land(effects: Effects, card: HTMLElement, field: Element): void {
  const box = card.getBoundingClientRect()
  const middle = box.left + box.width / 2
  flare(effects, card.querySelector(".lanes-card__flash"), 1, FLASH_MS)
  effects.animate(field, [shifted(0), { ...shifted(0, -3), offset: 0.25 }, shifted(0)], {
    duration: THUD_MS,
    easing: "ease-out",
    composite: "add",
  })
  effects.burst({ x: middle - DUST_OFFSET_PX, y: box.bottom }, { ...DUST, angle: [Math.PI, Math.PI * 1.3] })
  effects.burst({ x: middle + DUST_OFFSET_PX, y: box.bottom }, { ...DUST, angle: [-Math.PI * 0.3, 0] })
}

export function wear(effects: Effects, table: HTMLElement): void {
  for (const card of all(table, ".lanes-card")) {
    const after = card.querySelector<HTMLTemplateElement>(":scope > template")
    const worn = after?.content.querySelector(".card__duel-value--defence")
    if (worn) card.querySelector(".card__duel-value--defence")!.replaceWith(worn.cloneNode(true))
    if (!card.hasAttribute("data-out")) continue
    card.classList.add("is-out")
    effects.animate(
      card,
      [
        { opacity: 1, scale: "1" },
        { opacity: 0, scale: ".85" },
      ],
      { delay: WEAR_MS - LEAVE_FADE_MS, duration: LEAVE_FADE_MS, easing: "ease-in", fill: "forwards" },
    )
  }
}

export function leave(effects: Effects, table: HTMLElement): void {
  for (const side of all(table, ".lanes-lane__side")) {
    const cards = Array.from(side.children) as HTMLElement[]
    const staying = cards.filter((card) => !card.hasAttribute("data-out"))
    if (staying.length === cards.length) continue
    const from = effects.reduced ? [] : staying.map((card) => card.getBoundingClientRect().left)
    cards.filter((card) => card.hasAttribute("data-out")).forEach((card) => card.remove())
    placeSide(staying)
    if (effects.reduced) continue
    const moved = staying.map((card, index) => from[index] - card.getBoundingClientRect().left)
    staying.forEach((card, index) => {
      effects.animate(card, [shifted(moved[index]), shifted(0)], { duration: CLOSE_UP_MS, easing: "ease-in-out" })
    })
  }
}

export function draw(effects: Effects, place: HTMLElement): void {
  delete place.dataset.stageHeld
  effects.animate(
    place,
    [
      { ...shifted(0, 32), opacity: 0 },
      { ...shifted(0, -4), opacity: 1, offset: 0.7 },
      { ...shifted(0), opacity: 1 },
    ],
    { duration: DRAW_MS, easing: SNAP },
  )
}
