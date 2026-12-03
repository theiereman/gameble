import { bump, dust, stepped, type Layer } from "./duel_juice"

const THROW = "cubic-bezier(.15, .7, .3, 1)"
const ENTRY_PX = 90
const SLIDE_GAP_MS = 30

export function cardOf(board: ParentNode, side: string, index: string): HTMLElement | null {
  return board.querySelector<HTMLElement>(`[data-side="${side}"][data-index="${index}"]:not(template)`)
}

export function centre(rect: DOMRect): { x: number; y: number } {
  return { x: rect.left + rect.width / 2, y: rect.top + rect.height / 2 }
}

export type Place = { box: DOMRect; front: boolean }

export function rectsOf(board: ParentNode): Map<string, Place> {
  const places = new Map<string, Place>()
  for (const card of board.querySelectorAll<HTMLElement>(".duel-card[data-side][data-index]")) {
    places.set(`${card.dataset.side}:${card.dataset.index}`, {
      box: card.getBoundingClientRect(),
      front: card.dataset.front === "true",
    })
  }
  return places
}

// The new board's hand settles from where the old one stood: a card that moved slides and lands squashed, a card that
// joins the hand from the queue springs in and lands in a puff of dust, a card that comes into reach lights up.
export function settle(board: HTMLElement, before: ReadonlyMap<string, Place>, layer: Layer | null): Promise<void> {
  const landing: Animation[] = []
  let moved = 0
  for (const card of board.querySelectorAll<HTMLElement>(".duel-card[data-side][data-index]")) {
    const side = card.dataset.side ?? ""
    const old = before.get(`${side}:${card.dataset.index}`)
    const now = card.getBoundingClientRect()
    if (!old) {
      landing.push(enter(card, side === "mine", board, layer))
      continue
    }
    const dx = old.box.left - now.left
    const dy = old.box.top - now.top
    if (!old.front && card.dataset.front === "true") light(card)
    if (dx === 0 && dy === 0) continue
    const back = dx > 0 ? 6 : -6
    const slide = card.animate(
      [
        { transform: `translate(${dx}px, ${dy}px)` },
        { transform: `translate(${-back}px, 0px) scale(1.04, .96)`, offset: 0.7 },
        { transform: "none" },
      ],
      { duration: 240, delay: moved * SLIDE_GAP_MS, easing: THROW, fill: "both" },
    )
    landing.push(slide)
    moved++
  }
  return Promise.all(landing.map((animation) => animation.finished.catch(() => undefined))).then(() => undefined)
}

function enter(card: HTMLElement, mine: boolean, board: HTMLElement, layer: Layer | null): Animation {
  const from = mine ? ENTRY_PX : -ENTRY_PX
  const turn = mine ? 6 : -6
  const entry = card.animate(
    [
      { opacity: 0, transform: `translate(0px, ${from}px) rotate(${turn}deg)` },
      { opacity: 1, transform: `translate(0px, ${-from / 11}px) rotate(${-turn / 3}deg)`, offset: 0.7 },
      { opacity: 1, transform: "none" },
    ],
    { duration: 260, delay: 120, easing: THROW, fill: "both" },
  )
  window.setTimeout(() => {
    bump(board, mine ? 3 : -3)
    if (!layer) return
    const box = card.getBoundingClientRect()
    dust(layer, { x: box.left + box.width / 2, y: mine ? box.bottom : box.top }, box.width / 2)
  }, 380)
  return entry
}

function light(card: HTMLElement): void {
  card
    .querySelector(".duel-card__art")
    ?.animate(
      stepped([
        { filter: "grayscale(1) brightness(.45)" },
        { filter: "grayscale(.5) brightness(.8)", offset: 0.33 },
        { filter: "brightness(1.5)", offset: 0.66 },
        { filter: "none" },
      ]),
      { duration: 240 },
    )
}
