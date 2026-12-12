import Sortable from "sortablejs"
import { dispatchGameble } from "./events"
import { TOUCH_HOLD_MS } from "./showcase_order"

type SortableEvent = Sortable.SortableEvent

export type SortHost = {
  lifted(item: HTMLElement | null): void
  dropped(): void
  drop(item: HTMLElement, place: number | null): void
  remove(index: number): void
}

const FILLED = "[data-filled]"

// The fallback drag follows the pointer on every device, where the browser's own drag would leave touch and tests out.
const SHARED: Sortable.Options = {
  animation: 150,
  forceFallback: true,
  fallbackOnBody: true,
  fallbackTolerance: 4,
  delay: TOUCH_HOLD_MS,
  delayOnTouchOnly: true,
  filter: ".deck-actions",
  preventOnFilter: false,
  ghostClass: "deck-drag-ghost",
  fallbackClass: "deck-drag-float",
}

function pointOf(original: Event | undefined): { x: number; y: number } | null {
  if (!original) return null
  const point = "changedTouches" in original ? (original as TouchEvent).changedTouches[0] : (original as MouseEvent)
  return point ? { x: point.clientX, y: point.clientY } : null
}

function placeUnder(original: Event | undefined, queue: HTMLElement): number | null {
  const point = pointOf(original)
  const place = point && document.elementFromPoint(point.x, point.y)?.closest("li")
  const index = place ? Array.from(queue.children).indexOf(place) : -1
  return index === -1 ? null : index
}

function overOf(original: Event | undefined, selector: string): boolean {
  const point = pointOf(original)
  return Boolean(point && document.elementFromPoint(point.x, point.y)?.closest(selector))
}

const originalOf = (event: SortableEvent): Event | undefined =>
  (event as SortableEvent & { originalEvent?: Event }).originalEvent

// The deck and the collection pages as Sortable lists: a collection card is copied onto the deck, where it takes the
// place it is dropped on; a deck card does not move among the others, and dropped on the collection it leaves the deck.
export class DeckSortable {
  private formation?: Sortable
  private readonly pages = new Map<HTMLElement, Sortable>()
  private touch = false
  private swallow = false

  constructor(
    private readonly root: HTMLElement,
    private readonly host: SortHost,
  ) {}

  connect(queue: HTMLElement): void {
    this.root.addEventListener("pointerdown", this.notePointer, true)
    this.formation = Sortable.create(queue, {
      ...SHARED,
      group: { name: "deck", put: false },
      sort: false,
      draggable: FILLED,
      onStart: () => this.startLifting(),
      onEnd: (event) => this.endInFormation(event),
    })
  }

  disconnect(): void {
    this.root.removeEventListener("pointerdown", this.notePointer, true)
    this.formation?.destroy()
    this.pages.forEach((sortable) => sortable.destroy())
    this.pages.clear()
  }

  attach(list: HTMLElement): void {
    this.pages.set(
      list,
      Sortable.create(list, {
        ...SHARED,
        group: { name: "deck", pull: "clone", put: false },
        sort: false,
        draggable: ".deck-entry",
        // The card never enters the deck's list while dragged, which would push every place along.
        onMove: () => false,
        onStart: (event) => {
          this.start(event.item)
          document.addEventListener("pointermove", this.trackTarget)
          document.addEventListener("touchmove", this.trackTarget)
        },
        onEnd: (event) => this.endFromCollection(event),
      }),
    )
  }

  detach(list: HTMLElement): void {
    this.pages.get(list)?.destroy()
    this.pages.delete(list)
  }

  consumeClick(): boolean {
    const swallowed = this.swallow
    this.swallow = false
    return swallowed
  }

  private notePointer = (event: PointerEvent): void => {
    this.touch = event.pointerType === "touch"
  }

  private startLifting(): void {
    this.start(null)
    document.addEventListener("pointermove", this.trackRemoval)
    document.addEventListener("touchmove", this.trackRemoval)
  }

  private trackRemoval = (event: Event): void => {
    const removing = overOf(event, ".deck-collection")
    this.root.toggleAttribute("data-removing", removing)
    document.querySelector(".deck-drag-float")?.toggleAttribute("data-removing", removing)
  }

  private trackTarget = (event: Event): void => {
    const place = placeUnder(event, this.formation!.el)
    this.markTarget(place)
  }

  private markTarget(target: number | null): void {
    Array.from(this.formation!.el.children).forEach((place, index) =>
      place.toggleAttribute("data-drop-target", index === target),
    )
  }

  private start(item: HTMLElement | null): void {
    this.host.lifted(item)
    if (this.touch) dispatchGameble("gameble:touch-held", { held: true })
  }

  private end(): void {
    document.removeEventListener("pointermove", this.trackRemoval)
    document.removeEventListener("touchmove", this.trackRemoval)
    this.root.removeAttribute("data-removing")
    this.host.dropped()
    if (this.touch) dispatchGameble("gameble:touch-held", { held: false })
    this.swallow = true
    window.setTimeout(() => (this.swallow = false), 0)
  }

  private endFromCollection(event: SortableEvent): void {
    document.removeEventListener("pointermove", this.trackTarget)
    document.removeEventListener("touchmove", this.trackTarget)
    this.markTarget(null)
    const original = originalOf(event)
    if (overOf(original, ".deck-formation")) this.host.drop(event.item, placeUnder(original, this.formation!.el))
    this.end()
  }

  private endInFormation(event: SortableEvent): void {
    this.end()
    if (event.from !== event.to) return
    if (overOf(originalOf(event), ".deck-collection")) this.host.remove(event.oldIndex ?? 0)
  }
}
