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

// A tap picks a shooter, lets it go when tapped again, and aims it at a front card or at the exposed side.
export function tapOn(aim: Aim, tapped: { side: string; index: string; front: boolean }): Aim {
  if (tapped.side === "mine") return aim.card === tapped.index ? idle : aimWith(tapped.index)
  return tapped.front ? choose(aim, tapped.index) : aim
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

export function isPresence(stream: Element): boolean {
  return stream.getAttribute("target") === "duel-presence"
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
  said: string
}

export function shotOf(stream: Element): Shot | null {
  const template = stream.querySelector("template")
  const mark = template?.content.querySelector<HTMLElement>("[data-shot]")
  if (!mark) return null
  const { byMe, card, target, hit, damage, riposte, mineLife, theirsLife, said } = mark.dataset
  return {
    byMe: byMe === "true",
    card: card ?? "",
    target: target ?? EXPOSED,
    hit: hit === "true",
    damage: Number(damage),
    riposte: Number(riposte),
    mineLife: Number(mineLife),
    theirsLife: Number(theirsLife),
    said: said ?? "",
  }
}

export const IMPACT_CAP = 3000
export const SETTLE_MS = 300
export const PLAY_CAP = IMPACT_CAP - SETTLE_MS

// When each beat of a shot lands, in ms from the start of its impact. The other side's shot is first aimed in front
// of the player; a K.O. charges longer, holds the impact longer and keeps its banner up until the result.
export type Beats = {
  aim: number
  charge: number
  dash: number
  hitAt: number
  landAt: number
  riposteAt: number
  koAt: number | null
  end: number
}

const OPPONENT_AIM_MS = 790
const RIPOSTE_FLIGHT_MS = 220

export function impactBeats(shot: Shot): Beats {
  const aim = shot.byMe ? 0 : OPPONENT_AIM_MS
  const ko = knockedOut(shot)
  const big = ko && shot.hit
  const charge = big ? 420 : 110
  const dash = big ? 140 : 160
  const hitAt = aim + charge + dash
  const landAt = hitAt + (shot.hit ? (big ? 160 : 90) : 60)
  const riposteAt = hitAt + 240 + RIPOSTE_FLIGHT_MS
  const koAt = ko ? (shot.hit ? landAt : riposteAt + 30) : null
  const rest = shot.hit ? landAt + 600 : shot.riposte > 0 ? riposteAt + 500 : landAt + 470
  return {
    aim,
    charge,
    dash,
    hitAt,
    landAt,
    riposteAt,
    koAt,
    end: Math.min(koAt === null ? rest : koAt + 1500, PLAY_CAP),
  }
}

export function knockedOut(shot: Shot): boolean {
  return (shot.hit ? shot.damage : shot.riposte) > 0 && lifeAfter(shot, sideHit(shot)) <= 0
}

export type SideName = "mine" | "theirs"

export function sideHit(shot: Shot): SideName {
  if (shot.hit) return shot.byMe ? "theirs" : "mine"
  return shot.byMe ? "mine" : "theirs"
}

export function lifeAfter(shot: Shot, side: SideName): number {
  return side === "mine" ? shot.mineLife : shot.theirsLife
}
