import { motionReduced } from "../motion"
import { EASE_ENTER, EASE_LEAVE, REST, easeToward, leaning, tiltTarget, type Box } from "../tilt"
import type { Lean } from "./planes"

const MAX = 10

type Pointer = { x: number; y: number; layer: Element | null }
type Drifter = { follow(pointer: Pointer | null): void }

const drifters = new Set<Drifter>()
let listening: AbortController | undefined
let latest: Pointer | null = null
let frame: number | null = null

const layerOf = (node: EventTarget | null): Element | null => (node instanceof Element ? node.closest("dialog") : null)

const holds = ({ left, top, width, height }: Box, { x, y }: Pointer): boolean =>
  width > 0 && height > 0 && x >= left && x <= left + width && y >= top && y <= top + height

function sendLatest(): void {
  frame = null
  const pointer = motionReduced() ? null : latest
  for (const drifter of [...drifters]) drifter.follow(pointer)
}

function aim(pointer: Pointer | null): void {
  latest = pointer
  frame ??= requestAnimationFrame(sendLatest)
}

const onPoint = (event: PointerEvent) => aim({ x: event.clientX, y: event.clientY, layer: layerOf(event.target) })
const onGone = () => aim(null)
const onLift = (event: PointerEvent) => {
  if (event.pointerType === "touch") aim(null)
}

function listen(): void {
  listening = new AbortController()
  const { signal } = listening
  window.addEventListener("pointerdown", onPoint, { signal, passive: true })
  window.addEventListener("pointermove", onPoint, { signal, passive: true })
  window.addEventListener("pointerup", onLift, { signal })
  window.addEventListener("pointercancel", onGone, { signal })
  document.documentElement.addEventListener("pointerleave", onGone, { signal })
}

function stopListening(): void {
  listening?.abort()
  listening = undefined
  latest = null
  if (frame !== null) cancelAnimationFrame(frame)
  frame = null
}

// Follows the pointer from the window, for a card that stays flat: a button may cover it, and its page keeps every gesture.
export function attachDrift(card: HTMLElement, onLean: (lean: Lean) => void): () => void {
  let current = REST
  let target = REST
  let easing: number | null = null

  const ease = () => {
    easing = null
    current = easeToward(current, target, target === REST ? EASE_LEAVE : EASE_ENTER)
    onLean(leaning(current, MAX))
    if (current.rx !== target.rx || current.ry !== target.ry) schedule()
  }

  const schedule = () => {
    easing ??= requestAnimationFrame(ease)
  }

  const targetFor = (pointer: Pointer | null) => {
    if (!pointer) return REST
    const box = card.getBoundingClientRect()
    const under = holds(box, pointer) && pointer.layer === layerOf(card)
    return under ? tiltTarget(pointer.x, pointer.y, box, MAX) : REST
  }

  const drifter: Drifter = {
    follow(pointer) {
      const next = targetFor(pointer)
      if (next === REST && target === REST) return
      target = next
      schedule()
    },
  }

  drifters.add(drifter)
  if (!listening) listen()

  return () => {
    drifters.delete(drifter)
    if (easing !== null) cancelAnimationFrame(easing)
    if (drifters.size === 0) stopListening()
  }
}
