import { SETTLE_MS, lifeAfter, sideHit, type Shot, type Step } from "./duel"

const SHAKE_PX = 6
const RISE_PX = 24

export function cardOf(board: ParentNode, side: string, index: string): HTMLElement | null {
  return board.querySelector<HTMLElement>(`[data-side="${side}"][data-index="${index}"]`)
}

export function centre(rect: DOMRect): { x: number; y: number } {
  return { x: rect.left + rect.width / 2, y: rect.top + rect.height / 2 }
}

function run(element: Element, keyframes: Keyframe[], ms: number): Promise<void> {
  const animation = element.animate(keyframes, { duration: ms, easing: "ease-out", fill: "forwards" })
  return animation.finished.then(
    () => undefined,
    () => undefined,
  )
}

function drain(board: ParentNode, shot: Shot, ms: number): Promise<void> {
  const side = sideHit(shot)
  const life = board.querySelector<HTMLElement>(`.duel-life[data-owner="${side}"]`)
  const bar = life?.querySelector<HTMLProgressElement>("progress")
  const value = life?.querySelector<HTMLElement>(".duel-life__value")
  if (!bar || !value) return Promise.resolve()
  const from = bar.value
  const to = lifeAfter(shot, side)
  return new Promise((resolve) => {
    const started = performance.now()
    const frame = (now: number): void => {
      const progress = Math.min(1, (now - started) / ms)
      const current = Math.round(from + (to - from) * progress)
      bar.value = current
      value.textContent = (value.textContent ?? "").replace(/\d+/, String(current))
      if (progress < 1) requestAnimationFrame(frame)
      else resolve()
    }
    requestAnimationFrame(frame)
  })
}

function rise(board: ParentNode, float: HTMLElement, shot: Shot, ms: number): Promise<void> {
  const shooter = shot.byMe ? "mine" : "theirs"
  const life = board.querySelector<HTMLElement>(`.duel-life[data-owner="${shooter}"]`)
  if (!life) return Promise.resolve()
  const { x, y } = centre(life.getBoundingClientRect())
  float.textContent = `−${shot.riposte}`
  float.style.setProperty("--x", `${x}px`)
  float.style.setProperty("--y", `${y}px`)
  float.hidden = false
  return run(
    float,
    [
      { opacity: 1, transform: "translateY(0)" },
      { opacity: 0, transform: `translateY(-${RISE_PX}px)` },
    ],
    ms,
  ).then(() => {
    float.hidden = true
  })
}

export async function playSteps(
  board: ParentNode,
  float: HTMLElement,
  shot: Shot,
  steps: readonly Step[],
): Promise<void> {
  const shooter = cardOf(board, shot.byMe ? "mine" : "theirs", shot.card)
  const target = cardOf(board, shot.byMe ? "theirs" : "mine", shot.target)
  if (!shooter || !target) return
  for (const { name, ms } of steps) {
    if (name === "slide") {
      const from = centre(shooter.getBoundingClientRect())
      const to = centre(target.getBoundingClientRect())
      const lifted = getComputedStyle(shooter).transform
      const raised = lifted === "none" ? "" : `${lifted} `
      shooter.dataset.flying = ""
      await run(
        shooter,
        [{ transform: lifted }, { transform: `${raised}translate(${to.x - from.x}px, ${to.y - from.y}px)` }],
        ms,
      )
    } else if (name === "flash") {
      await run(target, [{ filter: "brightness(1)" }, { filter: "brightness(4)" }, { filter: "brightness(1)" }], ms)
    } else if (name === "fade") {
      await run(
        target,
        [
          { opacity: 1, transform: "scale(1)" },
          { opacity: 0, transform: "scale(0.6)" },
        ],
        ms,
      )
    } else if (name === "shake") {
      const offsets = [0, -SHAKE_PX, SHAKE_PX, -SHAKE_PX, SHAKE_PX, 0]
      await run(
        target,
        offsets.map((x) => ({ transform: `translateX(${x}px)` })),
        ms,
      )
    } else if (name === "riposte") {
      await rise(board, float, shot, ms)
    } else if (name === "drain") {
      await drain(board, shot, ms)
    }
  }
}

export function rectsOf(board: ParentNode): Map<string, DOMRect> {
  const rects = new Map<string, DOMRect>()
  for (const card of board.querySelectorAll<HTMLElement>("[data-side][data-index]")) {
    rects.set(`${card.dataset.side}:${card.dataset.index}`, card.getBoundingClientRect())
  }
  return rects
}

export function settle(board: ParentNode, before: ReadonlyMap<string, DOMRect>): void {
  for (const card of board.querySelectorAll<HTMLElement>("[data-side][data-index]")) {
    const old = before.get(`${card.dataset.side}:${card.dataset.index}`)
    if (!old) continue
    const now = card.getBoundingClientRect()
    const dx = old.left - now.left
    const dy = old.top - now.top
    if (dx === 0 && dy === 0) continue
    card.animate([{ transform: `translate(${dx}px, ${dy}px)` }, { transform: "none" }], {
      duration: SETTLE_MS,
      easing: "ease-out",
    })
  }
}
