// The state of aiming on the duel board: which hand card shoots and which target it is aimed at. The figures of every
// pair come from the server; nothing here computes a chance or a damage.
export const EXPOSED = "x"

export type Aim = { card: string | null; target: string | null }

export const idle: Aim = { card: null, target: null }

export function aimWith(card: string): Aim {
  return { card, target: null }
}

export function choose(aim: Aim, target: string): Aim {
  return aim.card === null ? aim : { card: aim.card, target }
}

export function isAiming(aim: Aim): boolean {
  return aim.card !== null
}

export function canShoot(aim: Aim): boolean {
  return aim.card !== null && aim.target !== null
}

export function targetField(target: string | null): string {
  return target === null || target === EXPOSED ? "" : target
}

// A board older than the one on screen arrived late: the screen keeps the newer.
export function isStale(current: number, incoming: number): boolean {
  return incoming <= current
}

export function incomingMoveNumber(stream: Element): number | null {
  const template = stream.querySelector("template")
  const board = template?.content.querySelector<HTMLElement>("[data-duel-move-number-value]")
  const value = board?.dataset.duelMoveNumberValue
  return value === undefined ? null : Number(value)
}
