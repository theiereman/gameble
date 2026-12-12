import { COUNT_UP_MS, countedAt } from "./count_up"
import type { CardSheet } from "./duel_lanes_details"
import { centreOf, particlesOn, type Burst } from "./duel_lanes_particles"
import { SCREEN_FLASH_MS } from "./duel_lanes_stage"
import { motionReduced } from "./motion"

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

// The scores climb to the figures the server drew; a page kept for later gets them back at once.
function countUp(result: HTMLElement): void {
  const figures = [...result.querySelectorAll<HTMLElement>(".lanes-result__figure")].map((element) => ({
    element,
    amount: Number(element.textContent),
  }))
  let started: number | null = null
  let over = false
  const show = (elapsed: number) => {
    for (const { element, amount } of figures) element.textContent = String(countedAt(amount, elapsed))
  }
  const finish = () => {
    over = true
    show(COUNT_UP_MS)
    delete result.dataset.counting
  }
  const step = (now: number) => {
    if (over) return
    started ??= now
    if (now - started >= COUNT_UP_MS) return finish()
    show(now - started)
    window.requestAnimationFrame(step)
  }
  result.dataset.counting = "true"
  show(0)
  document.addEventListener("turbo:before-cache", finish, { once: true })
  window.requestAnimationFrame(step)
}

function celebrate(result: HTMLElement): void {
  countUp(result)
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
