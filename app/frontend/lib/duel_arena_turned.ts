import type { Box } from "./bubble_place"
import type { Point } from "./duel_arena_drag"

export const TURNED_QUERY = "(orientation: portrait) and (max-width: 719px)"

type Measured = { getBoundingClientRect(): DOMRect }

// A phone held upright shows the board on its side (duel-arena-turned.css) while the browser still measures the upright
// screen: these give places as the board draws them, for comparing with each other only.
const turned = (): boolean => window.matchMedia?.(TURNED_QUERY).matches ?? false

export function boxOf(measured: Measured): Box {
  const { left, top, width, height } = measured.getBoundingClientRect()
  return turned() ? { left: top, top: -(left + width), width: height, height: width } : { left, top, width, height }
}

export function pointOf({ clientX, clientY }: { clientX: number; clientY: number }): Point {
  return turned() ? { x: clientY, y: -clientX } : { x: clientX, y: clientY }
}

export function elementAt({ x, y }: Point): Element | null {
  return (turned() ? document.elementFromPoint?.(-y, x) : document.elementFromPoint?.(x, y)) ?? null
}
