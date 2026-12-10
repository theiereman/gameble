import type { CardSheet } from "./duel_lanes_details"
import { FLASH_MS } from "./duel_lanes_stage"
import { motionReduced } from "./motion"

const APPEAR_MS = 200
const BURST_MS = 700
const BURST_REACH = [60, 96, 132]

export function focusResult(root: HTMLElement, sheet: CardSheet | null): void {
  if (sheet) {
    delete sheet.element.dataset.cardKey
    sheet.close()
  }
  root.querySelector<HTMLElement>("[data-lanes-result] h2")?.focus()
}

function throwSquares(burst: HTMLElement): void {
  const squares = Array.from(burst.children)
  burst.hidden = false
  squares.forEach((square, index) => {
    const angle = (index / squares.length) * 2 * Math.PI
    const reach = BURST_REACH[index % BURST_REACH.length]
    const end = `${Math.round(Math.cos(angle) * reach)}px ${Math.round(Math.sin(angle) * reach)}px`
    square.animate(
      [
        { translate: "0 0", opacity: 1 },
        { translate: end, opacity: 0 },
      ],
      { duration: BURST_MS, easing: "steps(7)", fill: "forwards" },
    )
  })
  window.setTimeout(() => (burst.hidden = true), BURST_MS)
}

function celebrate(result: HTMLElement): void {
  result.animate([{ opacity: 0 }, { opacity: 1 }], { duration: APPEAR_MS, easing: "steps(3)" })
  const flash = result.querySelector<HTMLElement>("[data-result-flash]")
  if (flash) {
    flash.hidden = false
    window.setTimeout(() => (flash.hidden = true), FLASH_MS)
  }
  result.querySelectorAll<HTMLElement>("[data-result-burst]").forEach(throwSquares)
}

// `live` when the result follows a turn played out in front of the player, rather than a page opened on it.
export function revealResult(root: HTMLElement, sheet: CardSheet | null, live: boolean): void {
  const result = root.querySelector<HTMLElement>("[data-lanes-result]")
  if (!result) return
  root.dataset.result = "shown"
  focusResult(root, sheet)
  if (live && !motionReduced()) celebrate(result)
}
