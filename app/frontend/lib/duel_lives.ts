import type { Point } from "./duel"
import { animate, burst, GOLD, parts, place, shake, stepped, type Layer } from "./duel_juice"

// The life bars of the duel board: one segment per hit point, threatened segments that blink while a shot is aimed,
// and a drain that empties them one by one.
export function lifeOf(board: ParentNode, owner: string): HTMLElement | null {
  return board.querySelector<HTMLElement>(`.duel-life[data-owner="${owner}"]`)
}

function segments(board: ParentNode, owner: string): HTMLElement[] {
  return Array.from(lifeOf(board, owner)?.querySelectorAll<HTMLElement>(".duel-life__segment") ?? [])
}

function standing(board: ParentNode, owner: string): number {
  return segments(board, owner).filter((segment) => !segment.hasAttribute("data-off")).length
}

export function threaten(board: ParentNode, owner: string, amount: number): void {
  const lit = standing(board, owner)
  segments(board, owner).forEach((segment, index) =>
    segment.toggleAttribute("data-threat", amount > 0 && index < lit && index >= lit - amount),
  )
}

export function calm(board: ParentNode): void {
  for (const segment of board.querySelectorAll(".duel-life__segment[data-threat]"))
    segment.removeAttribute("data-threat")
}

export function lifePoint(board: ParentNode, owner: string): Point | null {
  const value = lifeOf(board, owner)?.querySelector(".duel-life__value")
  if (!value) return null
  const box = value.getBoundingClientRect()
  return { x: box.left + box.width / 2, y: box.top + box.height / 2 }
}

export function drain(board: ParentNode, owner: string, to: number, at: number, per: number): void {
  const all = segments(board, owner)
  const figures = lifeOf(board, owner)?.querySelectorAll("[data-life]") ?? []
  const from = standing(board, owner)
  for (let left = from - 1, beat = 0; left >= Math.max(to, 0); left--, beat++) {
    const segment = all[left]
    window.setTimeout(
      () => {
        if (!segment) return
        segment.removeAttribute("data-threat")
        segment.setAttribute("data-off", "")
        animate(
          segment,
          stepped([{ opacity: 1, filter: "brightness(9)" }, { opacity: 1, offset: 0.5 }, { opacity: 0 }]),
          {
            duration: per * 2,
            fill: "none",
          },
        )
        for (const figure of figures) figure.textContent = (figure.textContent ?? "").replace(/\d+/, String(left))
      },
      at + beat * per,
    )
  }
}

export function flashLife(board: ParentNode, owner: string): void {
  animate(
    lifeOf(board, owner),
    stepped([
      { filter: "brightness(2.2)" },
      { filter: "none", offset: 0.33 },
      { filter: "brightness(1.7)", offset: 0.66 },
      { filter: "none" },
    ]),
    { duration: 240, fill: "none" },
  )
}

export function pop(layer: Layer, board: ParentNode, owner: string, amount: number): void {
  const element = parts(layer, "number").find((each) => each.dataset.owner === owner)
  const value = lifeOf(board, owner)?.querySelector(".duel-life__value")
  if (!element || !value) return
  const box = value.getBoundingClientRect()
  place(element, { x: box.left, y: owner === "theirs" ? box.bottom + 6 : box.top - 44 })
  element.textContent = `−${amount}`
  animate(
    element,
    [
      { opacity: 1, transform: "scale(0)", easing: "steps(1, end)" },
      { opacity: 1, transform: "scale(1.8)", offset: 0.08, easing: "steps(1, end)" },
      { opacity: 1, transform: "scale(.9)", offset: 0.16, easing: "steps(1, end)" },
      { opacity: 1, transform: "scale(1.15)", offset: 0.24, easing: "steps(1, end)" },
      { opacity: 1, transform: "scale(1)", offset: 0.32, easing: "ease-out" },
      { opacity: 1, transform: "translateY(-16px)", offset: 0.75, easing: "steps(2, end)" },
      { opacity: 0, transform: "translateY(-26px)" },
    ],
    { duration: 640, fill: "none" },
  )
}

export function knockout(layer: Layer, board: HTMLElement, owner: string): void {
  animate(
    lifeOf(board, owner)?.querySelector(".duel-life__bar"),
    stepped([
      { opacity: 1 },
      { opacity: 0.2, offset: 0.2 },
      { opacity: 1, offset: 0.4 },
      { opacity: 0.2, offset: 0.6 },
      { opacity: 1, offset: 0.8 },
      { opacity: 1 },
    ]),
    { duration: 400, delay: 160, fill: "none" },
  )
  const box = (board.querySelector(".duel-table__surface") ?? board).getBoundingClientRect()
  const centre = { x: box.left + box.width / 2, y: Math.min(box.top + box.height / 2, window.innerHeight / 2) }
  const [dim] = parts(layer, "dim")
  const [overlay] = parts(layer, "ko")
  if (overlay) place(overlay, centre)
  window.setTimeout(() => {
    animate(
      dim,
      stepped([{ opacity: 0 }, { opacity: 0.2, offset: 0.33 }, { opacity: 0.4, offset: 0.66 }, { opacity: 0.6 }]),
      {
        duration: 300,
      },
    )
    animate(overlay, [{ opacity: 1 }, { opacity: 1 }], { duration: 1 })
    animate(
      overlay?.querySelector(".duel-juice__ko-word"),
      stepped([
        { opacity: 0, transform: "scale(2.6)" },
        { opacity: 1, transform: "scale(.9)", offset: 0.45 },
        { opacity: 1, transform: "scale(1.04) translate(2px, 1px)", offset: 0.7 },
        { opacity: 1, transform: "scale(1)" },
      ]),
      { duration: 220 },
    )
    const rays = overlay?.querySelector(".duel-juice__rays")
    animate(rays, stepped([{ opacity: 0 }, { opacity: 0.5, offset: 0.5 }, { opacity: 1 }]), { duration: 200 })
    animate(rays, [{ rotate: "0deg" }, { rotate: "30deg" }], {
      duration: 450,
      iterations: Infinity,
      easing: "steps(3, end)",
    })
    animate(overlay?.querySelector(".duel-juice__ko-line"), stepped([{ opacity: 0 }, { opacity: 1 }]), {
      duration: 120,
      delay: 200,
      fill: "both",
    })
  }, 80)
  window.setTimeout(() => {
    shake(board, 6, 220)
    burst(layer, centre, 40, { colours: GOLD, lift: 520 })
  }, 180)
}
