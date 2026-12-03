import { Sparks, type BurstLook } from "./booster_sparks"
import type { Point } from "./duel"

// The effects of the duel board, played on the board's own elements and on a layer cloned from the board's template
// that covers the window, so pixels and shards outlive the board they burst from.
export const GOLD = ["#f4c542", "#ffc21a", "#fff3c4", "#fff3c4", "#ff8a1f", "#efe6cf"]
export const GREY = ["#8fa8bf", "#c9d6e2"]
export const SIDE_COLOURS: Record<string, readonly string[]> = {
  mine: ["#a4d007", "#fff", "#d8ff9a"],
  theirs: ["#ffb39a", "#fff", "#ffd9cc"],
}

const STEP = "steps(1, end)"
const THROW = "cubic-bezier(.15, .7, .3, 1)"
const SHARD_CUTS = [
  "0 8%,45% 0,100% 12%,90% 60%,100% 100%,40% 90%,0 100%,8% 50%",
  "6% 0,100% 0,94% 45%,100% 92%,55% 100%,0 88%,4% 40%",
  "0 0,60% 6%,100% 0,100% 70%,70% 100%,0 94%",
  "10% 4%,100% 0,90% 100%,30% 92%,0 60%",
]
const SHAKE_BEATS = [
  [0.9, -0.5],
  [-1, 0.6],
  [0.8, 0.7],
  [-0.9, -0.6],
  [0.7, -0.8],
  [-0.8, 0.5],
  [0.9, 0.3],
  [-0.7, -0.7],
  [0.8, 0.6],
  [-0.9, -0.2],
  [0.7, 0.4],
]

export type Layer = { root: HTMLElement; sparks: Sparks }

export function openLayer(template: HTMLTemplateElement): Layer | null {
  const root = (template.content.cloneNode(true) as DocumentFragment).firstElementChild as HTMLElement | null
  if (!root) return null
  document.body.append(root)
  const sparks = new Sparks(() => root.querySelector<HTMLCanvasElement>(".duel-juice__sparks"))
  sparks.origin()
  return { root, sparks }
}

export function closeLayer(layer: Layer, ms: number): void {
  for (const part of layer.root.querySelectorAll(".duel-juice__dim, .duel-juice__ko")) {
    const shown = Number(getComputedStyle(part).opacity)
    if (shown > 0)
      animate(part, stepped([{ opacity: shown }, { opacity: shown / 2 }, { opacity: 0 }]), { duration: 150 })
  }
  window.setTimeout(() => {
    layer.sparks.clear()
    layer.root.remove()
  }, ms)
}

export function parts(layer: Layer, name: string): HTMLElement[] {
  return Array.from(layer.root.querySelectorAll<HTMLElement>(`.duel-juice__${name}`))
}

export function animate(element: Element | null | undefined, frames: Keyframe[], options: KeyframeAnimationOptions) {
  return element?.animate(frames, { fill: "forwards", ...options })
}

export function stepped(frames: Keyframe[]): Keyframe[] {
  return frames.map((frame) => ({ easing: STEP, ...frame }))
}

export function place(element: HTMLElement, at: Point): void {
  element.style.setProperty("--x", `${Math.round(at.x)}px`)
  element.style.setProperty("--y", `${Math.round(at.y)}px`)
}

export function cover(element: HTMLElement, box: DOMRect): void {
  place(element, { x: box.left, y: box.top })
  element.style.setProperty("--w", `${Math.round(box.width)}px`)
  element.style.setProperty("--h", `${Math.round(box.height)}px`)
}

export function flash(layer: Layer, peak: number, tone: "white" | "cream"): void {
  const [screen] = parts(layer, "flash")
  if (!screen) return
  screen.dataset.tone = tone
  const at = [1, 0.75, 0.46, 0.17, 0]
  const offsets = [0, 0.2, 0.45, 0.7, 1]
  animate(screen, stepped(at.map((share, n) => ({ opacity: peak * share, offset: offsets[n] }))), {
    duration: 300,
    fill: "none",
  })
}

export function shake(board: HTMLElement, amp: number, ms: number): void {
  const still = { transform: "translate(0px, 0px) rotate(0deg)" }
  const frames = SHAKE_BEATS.map(([x, y], index) => {
    const decay = Math.pow(1 - (index + 1) / (SHAKE_BEATS.length + 1), 1.6)
    const turn = (index % 2 ? 1 : -1) * 0.7 * decay
    return {
      transform: `translate(${Math.round(x * amp * decay)}px, ${Math.round(y * amp * decay)}px) rotate(${turn.toFixed(2)}deg)`,
    }
  })
  animate(board, [still, ...frames, still], { duration: ms, fill: "none" })
}

export function bump(board: HTMLElement, dy: number): void {
  animate(board, [{ translate: "0 0" }, { translate: `0 ${dy}px`, offset: 0.25 }, { translate: "0 0" }], {
    duration: 140,
    fill: "none",
  })
}

export function ring(layer: Layer, index: number, at: Point, tone: string, delay: number, size: number): void {
  const element = parts(layer, "ring")[index]
  if (!element) return
  place(element, at)
  element.dataset.tone = tone
  animate(
    element,
    [
      { opacity: 1, transform: "rotate(45deg) scale(.4)" },
      { opacity: 1, transform: `rotate(45deg) scale(${size * 0.6})`, offset: 0.6 },
      { opacity: 0, transform: `rotate(45deg) scale(${size})` },
    ],
    { duration: 300, delay, easing: "steps(5, end)", fill: "none" },
  )
}

export function brackets(layer: Layer, box: DOMRect | null, tone?: string): void {
  const [element] = parts(layer, "brackets")
  if (!element) return
  if (!box) return void animate(element, stepped([{ opacity: 1 }, { opacity: 0 }]), { duration: 120 })
  cover(element, box)
  element.dataset.tone = tone ?? ""
  animate(
    element,
    [
      { opacity: 1, transform: "scale(1.5)" },
      { opacity: 1, transform: "scale(1)" },
    ],
    {
      duration: 120,
      easing: "steps(3, end)",
    },
  )
}

export function trails(layer: Layer, box: DOMRect, from: string, to: string, ms: number): void {
  parts(layer, "trail").forEach((trail, index) => {
    cover(trail, box)
    const opacity = 0.5 - index * 0.14
    animate(
      trail,
      [
        { opacity, transform: from },
        { opacity, transform: to, offset: 0.92 },
        { opacity: 0, transform: to },
      ],
      { duration: ms + 40, delay: 24 * (index + 1), easing: "cubic-bezier(.6, 0, .9, .4)", fill: "none" },
    )
  })
}

export function whiteOut(card: HTMLElement, ms: number): void {
  animate(
    card,
    stepped([
      { filter: "brightness(6) saturate(0)" },
      { filter: "brightness(6) saturate(0)", offset: 0.5 },
      { filter: "brightness(2.2)", offset: 0.75 },
      { filter: "none" },
    ]),
    { duration: ms, fill: "none" },
  )
}

export function shatter(layer: Layer, card: HTMLElement, power: number, chips: boolean): void {
  const box = card.getBoundingClientRect()
  parts(layer, "shard").forEach((shard, index) => {
    const col = index % 3
    const row = Math.floor(index / 3)
    cover(shard, box)
    shard.replaceChildren(likeness(card))
    shard.style.setProperty("--cut", cellCut(col, row, SHARD_CUTS[index % SHARD_CUTS.length]))
    shard.style.setProperty("--origin", `${((col + 0.5) / 3) * 100}% ${((row + 0.5) / 4) * 100}%`)
    const dx = (col - 1) * power * 0.9 + (Math.random() - 0.5) * power * 0.4
    const dy = (row - 1.5) * power * 0.5 - power * 0.5 + (Math.random() - 0.5) * power * 0.3
    const turn = (Math.random() < 0.5 ? -1 : 1) * (90 + Math.random() * 140)
    animate(
      shard,
      [
        { opacity: 1, transform: "translate(0px, 0px) rotate(0deg)" },
        { opacity: 1, transform: `translate(${dx * 0.8}px, ${dy * 0.8}px) rotate(${turn * 0.7}deg)`, offset: 0.55 },
        { opacity: 1, transform: `translate(${dx}px, ${dy + power * 0.6}px) rotate(${turn}deg)`, offset: 0.85 },
        { opacity: 0, transform: `translate(${dx}px, ${dy + power * 0.7}px) rotate(${turn}deg)` },
      ],
      { duration: 520, easing: THROW, fill: "none" },
    )
  })
  if (!chips) return
  const centre = { x: box.left + box.width / 2, y: box.top + box.height / 2 }
  parts(layer, "chip").forEach((chip, index) => {
    place(chip, centre)
    const angle = (index + 12) * 1.1
    animate(
      chip,
      [
        { opacity: 1, transform: "translate(0px, 0px) rotate(0deg)" },
        {
          opacity: 0,
          transform: `translate(${Math.cos(angle) * power * 1.6}px, ${Math.sin(angle) * power * 1.6}px) rotate(280deg)`,
        },
      ],
      { duration: 600, easing: THROW, fill: "none" },
    )
  })
}

function likeness(card: HTMLElement): HTMLElement {
  const copy = card.cloneNode(true) as HTMLElement
  for (const node of [copy, ...copy.querySelectorAll<HTMLElement>("*")]) {
    for (const name of ["id", "data-controller", "data-action", "data-side", "data-index"]) node.removeAttribute(name)
  }
  return copy
}

function cellCut(col: number, row: number, cut: string): string {
  const points = cut.split(",").map((pair) => {
    const [x = "0", y = "0"] = pair.trim().split(/\s+/)
    return `${((col + parseFloat(x) / 100) / 3) * 100}% ${((row + parseFloat(y) / 100) / 4) * 100}%`
  })
  return `polygon(${points.join(",")})`
}

export function puffs(layer: Layer, at: Point): void {
  parts(layer, "puff").forEach((puff, index) => {
    const angle = (index / 6) * Math.PI * 2 + 0.3
    place(puff, at)
    animate(
      puff,
      [
        { opacity: 0, transform: "translate(0px, 0px) scale(.3)" },
        { opacity: 0.9, transform: "translate(0px, 0px) scale(.4)", offset: 0.06 },
        { opacity: 0, transform: `translate(${Math.cos(angle) * 70}px, ${Math.sin(angle) * 56}px) scale(2.6)` },
      ],
      { duration: 800, easing: THROW, fill: "none" },
    )
  })
}

export function dissolve(card: HTMLElement, base: string): void {
  card.removeAttribute("data-shooter")
  card.removeAttribute("data-foe")
  const shares = [1, 0.6, 0.3, 0.1, 0]
  const scales = [1, 0.97, 0.94, 0.92, 0.9]
  animate(card, stepped(shares.map((opacity, n) => ({ opacity, transform: `${base} scale(${scales[n]})` }))), {
    duration: 200,
  })
}

// A spent card is knocked off the table like a card thrown out of a capsule: squashed by the blow, it flies up and
// away, spinning, and falls off the screen.
export function eject(layer: Layer, card: HTMLElement): void {
  const [flier] = parts(layer, "ejected")
  if (!flier) return
  const box = card.getBoundingClientRect()
  const away = box.left + box.width / 2 < window.innerWidth / 2 ? -1 : 1
  const drop = window.innerHeight - box.top + box.height
  cover(flier, box)
  flier.replaceChildren(likeness(card))
  animate(card, [{ opacity: 0 }, { opacity: 0 }], { duration: 1 })
  puffs(layer, { x: box.left + box.width / 2, y: box.top + box.height / 2 })
  const at = (x: number, y: number, turn: number, sx: number, sy = sx) =>
    `translate(${Math.round(x)}px, ${Math.round(y)}px) rotate(${turn}deg) scale(${sx}, ${sy})`
  animate(
    flier,
    [
      { opacity: 1, transform: at(0, 0, 0, 1) },
      { opacity: 1, transform: at(0, 8, away * -4, 1.16, 0.82), offset: 0.12, easing: "cubic-bezier(.2,.9,.4,1)" },
      {
        opacity: 1,
        transform: at(away * 150, -180, away * 40, 1.14),
        offset: 0.42,
        easing: "cubic-bezier(.6,0,.9,.5)",
      },
      {
        opacity: 1,
        transform: at(away * 330, -110, away * 190, 1.04),
        offset: 0.62,
        easing: "cubic-bezier(.5,0,.9,.6)",
      },
      { opacity: 1, transform: at(away * 560, drop, away * 430, 0.9) },
    ],
    { duration: 820, fill: "none" },
  )
}

export function bolt(layer: Layer, from: Point, to: Point, owner: string): void {
  const middle = { x: (from.x + to.x) / 2 + 60, y: (from.y + to.y) / 2 - 30 }
  const at = (point: Point) => `translate(${point.x}px, ${point.y}px)`
  parts(layer, "bolt").forEach((element, index) => {
    element.dataset.owner = owner
    const opacity = 1 - index * 0.25
    animate(
      element,
      [
        { opacity, transform: at(from) },
        { opacity, transform: at(middle), offset: 0.5 },
        { opacity, transform: at(to), offset: 0.97 },
        { opacity: 0, transform: at(to) },
      ],
      { duration: 220, delay: index * 25, easing: "ease-in", fill: "none" },
    )
  })
}

export function band(layer: Layer, box: DOMRect, y: number): void {
  const [element] = parts(layer, "band")
  if (!element) return
  place(element, { x: box.left, y: y - 6 })
  element.style.setProperty("--w", `${Math.round(box.width)}px`)
  animate(
    element,
    [
      { opacity: 0, transform: "scaleX(.2)" },
      { opacity: 1, transform: "scaleX(1)", offset: 0.15 },
      { opacity: 0, transform: "scaleX(1.7) scaleY(4)" },
    ],
    { duration: 360, fill: "none" },
  )
}

export function glitch(layer: Layer, board: HTMLElement): void {
  animate(
    board,
    stepped([
      { filter: "brightness(1.5)" },
      { filter: "brightness(1.2)", offset: 0.2 },
      { filter: "contrast(1.4)", offset: 0.4 },
      { filter: "none", offset: 0.65 },
      { filter: "none" },
    ]),
    { duration: 420, fill: "none" },
  )
  const [scan] = parts(layer, "scan")
  const levels = [0.9, 0.4, 0.75, 0.2, 0]
  const offsets = [0, 0.25, 0.45, 0.7, 1]
  animate(scan, stepped(levels.map((opacity, n) => ({ opacity, offset: offsets[n] }))), { duration: 520, fill: "none" })
  parts(layer, "tear").forEach((tear, index) => {
    const side = index % 2 ? -1 : 1
    animate(
      tear,
      stepped([
        { opacity: 0, transform: "translateX(0px)" },
        { opacity: 1, transform: `translateX(${18 * side}px)`, offset: 0.1 },
        { opacity: 0.6, transform: `translateX(${-9 * side}px)`, offset: 0.4 },
        { opacity: 0, transform: "translateX(0px)", offset: 0.6 },
        { opacity: 0, transform: "translateX(0px)" },
      ]),
      { duration: 380, delay: index * 70, fill: "none" },
    )
  })
}

export function burst(layer: Layer, at: Point, count: number, look?: BurstLook): void {
  layer.sparks.burst(at, count, look)
}

export function dust(layer: Layer, at: Point, reach: number): void {
  layer.sparks.dust(at, reach)
}
