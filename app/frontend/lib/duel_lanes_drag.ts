const DRAG_THRESHOLD = 6

export type DragHooks = {
  started: () => void
  moved: (x: number, y: number) => void
  dropped: (x: number, y: number) => void
  cancelled: () => void
  ended: () => void
}

export class CardDrag {
  active = false
  readonly done: Promise<void>
  private readonly origin: { x: number; y: number }
  private readonly pointer: number
  private finish!: () => void

  constructor(
    readonly card: HTMLElement,
    event: PointerEvent,
    private readonly hooks: DragHooks,
  ) {
    this.origin = { x: event.clientX, y: event.clientY }
    this.pointer = event.pointerId
    this.done = new Promise<void>((resolve) => (this.finish = resolve))
    window.addEventListener("pointermove", this.move)
    window.addEventListener("pointerup", this.release)
    window.addEventListener("pointercancel", this.interrupt)
    window.addEventListener("offline", this.cancel)
  }

  get index(): number {
    return Number(this.card.dataset.index)
  }

  end(): void {
    window.removeEventListener("pointermove", this.move)
    window.removeEventListener("pointerup", this.release)
    window.removeEventListener("pointercancel", this.interrupt)
    window.removeEventListener("offline", this.cancel)
    this.hooks.ended()
    this.finish()
  }

  readonly cancel = (): void => {
    this.end()
    if (this.active) this.hooks.cancelled()
  }

  private readonly interrupt = (event: PointerEvent): void => {
    if (event.pointerId === this.pointer) this.cancel()
  }

  private readonly move = (event: PointerEvent): void => {
    if (event.pointerId !== this.pointer) return
    if (!this.active) {
      if (Math.hypot(event.clientX - this.origin.x, event.clientY - this.origin.y) < DRAG_THRESHOLD) return
      this.active = true
      this.hooks.started()
    }
    this.hooks.moved(event.clientX, event.clientY)
  }

  private readonly release = (event: PointerEvent): void => {
    if (event.pointerId !== this.pointer) return
    this.end()
    if (this.active) this.hooks.dropped(event.clientX, event.clientY)
  }
}

export function laneAt(lanes: HTMLElement[], x: number, y: number): number | null {
  const lane = lanes.find((candidate) => {
    const box = candidate.getBoundingClientRect()
    return x >= box.left && x <= box.right && y >= box.top && y <= box.bottom
  })
  return lane ? Number(lane.dataset.lane) : null
}

export function pointReticle(reticle: HTMLElement, card: HTMLElement, x: number, y: number, locked: boolean): void {
  const box = card.getBoundingClientRect()
  const from = { x: box.left + box.width / 2, y: box.top + box.height / 2 }
  const style = reticle.style
  style.setProperty("--x0", `${from.x}px`)
  style.setProperty("--y0", `${from.y}px`)
  style.setProperty("--x", `${x}px`)
  style.setProperty("--y", `${y}px`)
  style.setProperty("--len", `${Math.hypot(x - from.x, y - from.y)}px`)
  style.setProperty("--angle", `${Math.atan2(y - from.y, x - from.x)}rad`)
  reticle.toggleAttribute("data-locked", locked)
  reticle.hidden = false
}
