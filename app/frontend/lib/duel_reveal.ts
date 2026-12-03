import { motionReduced } from "./motion"
import { animate, burst, closeLayer, flash, GOLD, openLayer, ring, stepped } from "./duel_juice"

const CELEBRATION_MS = 1800
const POT_COLOURS = [...GOLD, "#66c0f4"]

export function swapBanner(banner: HTMLElement, text: string): void {
  if (banner.textContent === text) return
  banner.textContent = text
  banner.removeAttribute("data-tone")
  if (motionReduced()) return
  animate(
    banner,
    stepped([
      { opacity: 0.35, translate: "-3px 0px" },
      { opacity: 0.7, translate: "1px 0px", offset: 0.5 },
      { opacity: 1, translate: "0px 0px" },
    ]),
    {
      duration: 90,
      fill: "none",
    },
  )
}

// A won duel bursts open like a capsule: a cream flash, a gold ring and a fountain of pixels from what was won.
export function celebrate(result: HTMLElement, juice: HTMLTemplateElement): void {
  if (result.dataset.outcome !== "win") return
  const prize = result.querySelector(".duel-capsule") ?? result.querySelector(".duel-result__verdict")
  if (!prize) return
  window.setTimeout(() => {
    const layer = openLayer(juice)
    if (!layer) return
    const box = prize.getBoundingClientRect()
    const at = { x: box.left + box.width / 2, y: box.top + box.height / 2 }
    flash(layer, 0.45, "cream")
    ring(layer, 0, at, "gold", 0, 8)
    burst(layer, at, 70, { colours: POT_COLOURS })
    closeLayer(layer, CELEBRATION_MS)
  }, 260)
}
