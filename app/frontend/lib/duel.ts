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

export type Point = { x: number; y: number }

export type Box = { token: string; left: number; top: number; right: number; bottom: number }

export const DRAG_SLOP = 8

export function isDrag(from: Point, to: Point): boolean {
  return Math.hypot(to.x - from.x, to.y - from.y) >= DRAG_SLOP
}

export function targetAt(boxes: readonly Box[], point: Point): string | null {
  const found = boxes.find(
    (box) => point.x >= box.left && point.x <= box.right && point.y >= box.top && point.y <= box.bottom,
  )
  return found?.token ?? null
}

export type Shot = {
  byMe: boolean
  card: string
  target: string
  hit: boolean
  damage: number
  riposte: number
  mineLife: number
  theirsLife: number
}

export function shotOf(stream: Element): Shot | null {
  const template = stream.querySelector("template")
  const mark = template?.content.querySelector<HTMLElement>("[data-shot]")
  if (!mark) return null
  const { byMe, card, target, hit, damage, riposte, mineLife, theirsLife } = mark.dataset
  return {
    byMe: byMe === "true",
    card: card ?? "",
    target: target ?? EXPOSED,
    hit: hit === "true",
    damage: Number(damage),
    riposte: Number(riposte),
    mineLife: Number(mineLife),
    theirsLife: Number(theirsLife),
  }
}

export type StepName = "line" | "slide" | "flash" | "fade" | "shake" | "riposte" | "drain"

export type Step = { name: StepName; ms: number }

export const IMPACT_CAP = 3000
export const SETTLE_MS = 300

const STEP_MS: Record<StepName, number> = {
  line: 300,
  slide: 300,
  flash: 120,
  fade: 400,
  shake: 300,
  riposte: 400,
  drain: 500,
}

export function impactPlan(shot: Shot, reduced: boolean): Step[] {
  if (reduced) return []
  const names: StepName[] = shot.byMe ? [] : ["line"]
  names.push("slide")
  if (shot.hit) names.push("flash", "fade")
  else names.push("shake", ...(shot.riposte > 0 ? (["riposte"] as const) : []))
  if (shot.hit ? shot.damage > 0 : shot.riposte > 0) names.push("drain")
  return names.map((name) => ({ name, ms: STEP_MS[name] }))
}

export function planDuration(plan: readonly Step[]): number {
  return plan.reduce((total, step) => total + step.ms, 0) + SETTLE_MS
}

export type SideName = "mine" | "theirs"

export function sideHit(shot: Shot): SideName {
  if (shot.hit) return shot.byMe ? "theirs" : "mine"
  return shot.byMe ? "mine" : "theirs"
}

export function lifeAfter(shot: Shot, side: SideName): number {
  return side === "mine" ? shot.mineLife : shot.theirsLife
}
