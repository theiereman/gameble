import type { CardSheet } from "./duel_lanes_details"
import { centreOf, particlesOn, type Burst } from "./duel_lanes_particles"
import { SCREEN_FLASH_MS } from "./duel_lanes_stage"
import { motionReduced } from "./motion"

const APPEAR_MS = 200
const FLASH_PEAK = 0.45
const WIN: Burst = {
  count: 90,
  colours: ["--color-gold", "--color-lanes-mine", "--color-text-max"],
  speed: [220, 760],
  life: [0.9, 1.6],
  lift: 320,
}
const POT: Burst = { ...WIN, count: 50, colours: ["--color-gold", "--color-text-max"] }

export function focusResult(root: HTMLElement, sheet: CardSheet | null): void {
  if (sheet) {
    delete sheet.element.dataset.cardKey
    sheet.close()
  }
  root.querySelector<HTMLElement>("[data-lanes-result] h2")?.focus()
}

function celebrate(result: HTMLElement): void {
  result.animate([{ opacity: 0 }, { opacity: 1 }], { duration: APPEAR_MS, easing: "ease-out" })
  const flash = result.querySelector<HTMLElement>("[data-result-flash]")
  const canvas = result.querySelector<HTMLCanvasElement>("[data-result-sparks]")
  if (!flash || !canvas) return
  flash.hidden = false
  flash.animate([{ opacity: FLASH_PEAK }, { opacity: 0 }], { duration: SCREEN_FLASH_MS, easing: "ease-out" })
  window.setTimeout(() => (flash.hidden = true), SCREEN_FLASH_MS)
  const particles = particlesOn(canvas)
  particles.burst(centreOf(result.querySelector(".lanes-result__scores")!), WIN)
  const pot = result.querySelector(".lanes-pot--won")
  if (pot) particles.burst(centreOf(pot), POT)
}

// `live` when the result follows a turn played out in front of the player, rather than a page opened on it.
export function revealResult(root: HTMLElement, sheet: CardSheet | null, live: boolean): void {
  const result = root.querySelector<HTMLElement>("[data-lanes-result]")
  if (!result) return
  root.dataset.result = "shown"
  focusResult(root, sheet)
  if (live && !motionReduced()) celebrate(result)
}
