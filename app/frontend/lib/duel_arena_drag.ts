import { boxOf, pointOf } from "./duel_arena_turned"
import { dispatchGameble } from "./events"
import { motionReduced } from "./motion"

export type Point = { x: number; y: number }

export type DragHooks = {
  lift: (card: HTMLElement) => void
  aim: (point: Point) => void
  drop: (card: HTMLElement, point: Point) => void
}

export const DRAGGING = "arena-hand__card--dragging"

const THRESHOLD = 6
const GLIDE_MS = 200

export function travelled(from: Point, to: Point): boolean {
  return Math.hypot(to.x - from.x, to.y - from.y) > THRESHOLD
}

export function tilt(dx: number): number {
  return Math.max(-12, Math.min(12, dx / 6))
}

// A card picked up with the pointer follows it under the finger, tilted by its speed, instead of the browser's drag ghost.
export class CardDrag {
  moved = false
  private readonly card: HTMLElement
  private readonly start: Point
  private last: Point
  private readonly abort = new AbortController()

  constructor(
    event: PointerEvent,
    private readonly hooks: DragHooks,
  ) {
    this.card = event.currentTarget as HTMLElement
    this.start = pointOf(event)
    this.last = this.start
    if (event.pointerType === "touch") this.holdTouch()
    const options = { signal: this.abort.signal }
    window.addEventListener("pointermove", (moved) => this.follow(moved), options)
    window.addEventListener("pointerup", (released) => this.release(released), options)
    window.addEventListener("pointercancel", () => this.cancel(), options)
  }

  cancel(): void {
    this.abort.abort()
    if (!this.moved) return
    this.settle()
    window.setTimeout(() => (this.moved = false))
  }

  // In the apps a card pulled down the screen would also pull the page to refresh it.
  private holdTouch(): void {
    dispatchGameble("gameble:touch-held", { held: true })
    this.abort.signal.addEventListener("abort", () => dispatchGameble("gameble:touch-held", { held: false }))
  }

  private follow(event: PointerEvent): void {
    const point = pointOf(event)
    if (!this.moved && !travelled(this.start, point)) return
    if (!this.moved) {
      this.moved = true
      this.card.classList.add(DRAGGING)
      this.hooks.lift(this.card)
    }
    event.preventDefault()
    this.card.style.setProperty("--drag-x", `${point.x - this.start.x}px`)
    this.card.style.setProperty("--drag-y", `${point.y - this.start.y}px`)
    this.card.style.setProperty("--drag-tilt", `${tilt(point.x - this.last.x)}deg`)
    this.last = point
    this.hooks.aim(point)
  }

  private release(event: PointerEvent): void {
    this.abort.abort()
    if (!this.moved) return
    this.hooks.drop(this.card, pointOf(event))
    window.setTimeout(() => (this.moved = false))
  }

  private settle(): void {
    glide(this.card, () => {})
  }
}

type Flight = { leaves?: () => void; lands?: () => void }

// Moves the card to wherever `move` puts it, then animates it from where it was on screen to its new place.
export function glide(card: HTMLElement, move: () => void, { leaves = () => {}, lands = () => {} }: Flight = {}): void {
  const before = boxOf(card)
  move()
  card.classList.remove(DRAGGING)
  for (const name of ["--drag-x", "--drag-y", "--drag-tilt"]) card.style.removeProperty(name)
  const after = boxOf(card)
  if (motionReduced() || !after.width || typeof card.animate !== "function") return
  const dx = before.left + before.width / 2 - (after.left + after.width / 2)
  const dy = before.top + before.height / 2 - (after.top + after.height / 2)
  const scale = before.width / after.width
  leaves()
  const flight = card.animate(
    [
      { translate: `${dx}px ${dy}px`, scale: `${scale}` },
      { translate: "0 0", scale: "1" },
    ],
    {
      duration: GLIDE_MS,
      easing: "cubic-bezier(0.2, 0.8, 0.2, 1)",
    },
  )
  flight.onfinish = lands
}
