import { impactBeats, lifeAfter, sideHit, type Beats, type Point, type Shot, type SideName } from "./duel"
import {
  animate,
  band,
  bolt,
  brackets,
  burst,
  dissolve,
  dust,
  flash,
  glitch,
  GOLD,
  GREY,
  puffs,
  ring,
  shake,
  shatter,
  SIDE_COLOURS,
  stepped,
  trails,
  whiteOut,
  type Layer,
} from "./duel_juice"
import { calm, drain, flashLife, knockout, lifePoint, pop, threaten } from "./duel_lives"
import { cardOf, centre } from "./duel_motion"

export type Stage = {
  board: HTMLElement
  banner: HTMLElement
  layer: Layer
  sweep: (from: Point, to: Point) => void
  retract: () => void
  incoming: DocumentFragment | null
}

const OVERLAP_SHARE = 1 / 3
const LIFT_PX = 16

// The shot played on the board it was aimed on, before the next board renders: the other side's aim first, then the
// anticipation, the rush, the hit-stop, and what the hit or the miss costs.
export function playImpact(stage: Stage, shot: Shot): Promise<void> {
  const beats = impactBeats(shot)
  const shooterSide = shot.byMe ? "mine" : "theirs"
  const targetSide = shot.byMe ? "theirs" : "mine"
  const shooter = cardOf(stage.board, shooterSide, shot.card)
  const target = cardOf(stage.board, targetSide, shot.target)
  if (!shooter || !target) return Promise.resolve()
  const at = (ms: number, beat: () => void) => window.setTimeout(beat, ms)
  if (!shot.byMe) aimAt(stage, shot, shooter, target, at)
  strike(stage, shot, beats, shooter, target, at)
  return new Promise((resolve) => at(beats.end, resolve))
}

type At = (ms: number, beat: () => void) => void

function aimAt(stage: Stage, shot: Shot, shooter: HTMLElement, target: HTMLElement, at: At): void {
  const from = shooter.getBoundingClientRect()
  const to = target.getBoundingClientRect()
  shooter.setAttribute("data-foe", "")
  animate(shooter, [{ transform: "none" }, { transform: `translate(0px, ${LIFT_PX}px)` }], {
    duration: 140,
    easing: "cubic-bezier(.3, 1.6, .5, 1)",
  })
  at(150, () =>
    stage.sweep({ x: from.left + from.width / 2, y: from.bottom + 12 }, { x: to.left + to.width / 2, y: to.top }),
  )
  at(450, () => {
    brackets(stage.layer, to, "theirs")
    target.setAttribute("data-locked", "")
    showPlate(target, stage.incoming)
    threaten(stage.board, "mine", shot.hit ? shot.damage : 0)
    threaten(stage.board, "theirs", shot.hit ? 0 : shot.riposte)
  })
  at(570, () =>
    animate(
      target,
      stepped([
        { transform: "translate(2px, 0px)" },
        { transform: "translate(-2px, 1px)", offset: 0.2 },
        { transform: "translate(2px, -1px)", offset: 0.4 },
        { transform: "translate(-2px, 0px)", offset: 0.6 },
        { transform: "translate(1px, 1px)", offset: 0.8 },
        { transform: "none" },
      ]),
      { duration: 300, fill: "none" },
    ),
  )
  at(impactBeats(shot).aim, () => {
    brackets(stage.layer, null)
    stage.retract()
    target.removeAttribute("data-locked")
    showPlate(target, null)
    calm(stage.board)
  })
}

function showPlate(target: HTMLElement, plate: DocumentFragment | null): void {
  const slot = target.querySelector<HTMLElement>(".duel-card__figure")
  if (!slot) return
  slot.replaceChildren(...(plate ? [plate.cloneNode(true)] : []))
  slot.hidden = plate === null
}

function strike(stage: Stage, shot: Shot, beats: Beats, shooter: HTMLElement, target: HTMLElement, at: At): void {
  const { board, layer } = stage
  const up = shot.byMe
  const lift = up ? -LIFT_PX : LIFT_PX
  const start = shooter.getBoundingClientRect()
  const goal = target.getBoundingClientRect()
  const aim = centre(goal)
  const from = centre(start)
  const overlap = goal.height * OVERLAP_SHARE
  const dx = Math.round(aim.x - from.x)
  const dy = Math.round(aim.y - from.y + (up ? overlap : -overlap))
  const tilt = dx === 0 ? 0 : dx > 0 ? 8 : -8
  const contact = { x: aim.x, y: up ? goal.bottom - 30 : goal.top + 30 }
  const LIFT = `translate(0px, ${lift}px)`
  const HIT = `translate(${dx}px, ${dy}px) rotate(${tilt}deg)`
  const RECOIL = `translate(${Math.round(dx * 0.9)}px, ${Math.round(dy + (up ? 40 : -40))}px) rotate(0deg)`
  const WIND = `translate(${-tilt}px, ${lift + (up ? 8 : -8)}px) rotate(${-tilt / 2}deg) scale(1.06, .92)`
  const big = beats.koAt !== null && shot.hit
  const exposed = !target.classList.contains("duel-card")
  const foe = sideHit({ ...shot, hit: true })
  const self = sideHit({ ...shot, hit: false })
  const t0 = beats.aim

  at(t0, () => {
    shooter.setAttribute("data-flying", "")
    if (big) {
      shooter.setAttribute("data-charge", "")
      animate(shooter, fuse(lift), { duration: beats.charge })
    } else animate(shooter, [{ transform: LIFT }, { transform: WIND }], { duration: beats.charge, easing: "ease-out" })
  })
  at(t0 + beats.charge, () => {
    const rest = big ? LIFT : WIND
    animate(shooter, [{ transform: rest }, { transform: `${HIT} scale(1.05, .95)` }], {
      duration: beats.dash,
      easing: "cubic-bezier(.6, 0, .9, .4)",
    })
    trails(layer, start, rest, HIT, beats.dash)
  })
  at(beats.hitAt, () => {
    const hold = beats.landAt - beats.hitAt
    whiteOut(target, hold + 60)
    if (!shot.hit) {
      dust(layer, contact, 30)
      burst(layer, contact, 12, { colours: GREY, speed: [120, 360], life: [0.4, 0.8] })
      return ring(layer, 0, contact, "grey", 0, 3)
    }
    animate(shooter, [{ transform: `${HIT} scale(1.08)` }, { transform: `${HIT} scale(1.08)` }], { duration: hold })
    animate(target, [{ transform: "scale(1.08)" }, { transform: "scale(1.08)" }], { duration: hold, fill: "none" })
    flash(layer, big ? 0.6 : 0.5, big ? "cream" : "white")
    shake(board, big ? 14 : 10, 460)
    ring(layer, 0, contact, "white", 0, 5)
    if (big) {
      band(layer, (board.querySelector(".duel-table__surface") ?? board).getBoundingClientRect(), contact.y)
      glitch(layer, board)
    }
  })
  if (shot.hit) return land(stage, shot, beats, { shooter, target, exposed, big, foe, HIT, RECOIL, contact, aim }, at)
  const MID = `translate(${Math.round(dx * 0.4)}px, ${Math.round(dy * 0.4)}px) rotate(${-tilt * 1.2}deg)`
  at(beats.landAt, () => {
    animate(target, stepped([0, -6, 6, -6, 6, 0].map((x, n) => ({ transform: `translateX(${x}px)`, offset: n / 5 }))), {
      duration: 200,
      fill: "none",
    })
    animate(shooter, [{ transform: HIT }, { transform: MID, offset: 0.5 }, { transform: LIFT }], {
      duration: 240,
      easing: "cubic-bezier(.15, .7, .3, 1)",
    })
    slam(stage.banner, shot.said, beats.koAt === null ? "miss" : "ko", true)
  })
  if (shot.riposte <= 0) return at(beats.landAt + 270, () => dissolve(shooter, LIFT))
  const ko = beats.koAt !== null
  at(beats.riposteAt - 220, () => {
    const home = lifePoint(board, self)
    if (home) bolt(layer, contact, home, self)
  })
  at(beats.riposteAt, () => {
    flashLife(board, self)
    shake(board, ko ? 14 : 6, ko ? 460 : 300)
    const home = lifePoint(board, self)
    if (home) burst(layer, home, 16, { colours: SIDE_COLOURS[self], speed: [120, 420], life: [0.4, 0.8] })
    if (ko) {
      flash(layer, 0.6, "cream")
      glitch(layer, board)
    }
    pop(layer, board, self, shot.riposte)
    drain(board, self, lifeAfter(shot, self), 0, ko ? 40 : 60)
  })
  if (ko) return at(beats.koAt ?? beats.riposteAt, () => knockout(layer, board, self))
  at(beats.riposteAt + 300, () => dissolve(shooter, LIFT))
}

type Landing = {
  shooter: HTMLElement
  target: HTMLElement
  exposed: boolean
  big: boolean
  foe: SideName
  HIT: string
  RECOIL: string
  contact: Point
  aim: Point
}

function land(stage: Stage, shot: Shot, beats: Beats, hit: Landing, at: At): void {
  const { board, layer } = stage
  at(beats.landAt, () => {
    if (hit.exposed) {
      animate(
        hit.target,
        stepped([-8, 8, -4, 0, 0].map((x, n) => ({ transform: `translateX(${x}px)`, offset: n / 4 }))),
        { duration: 240, fill: "none" },
      )
    } else {
      shatter(layer, hit.target, hit.big ? 150 : 100, hit.big)
      animate(hit.target, [{ opacity: 0 }, { opacity: 0 }], { duration: 1 })
    }
    burst(layer, hit.contact, hit.big ? 90 : 40, hit.big ? { colours: GOLD } : undefined)
    if (hit.big) {
      puffs(layer, hit.aim)
      ring(layer, 1, hit.aim, "gold", 80, 8)
    }
    animate(hit.shooter, [{ transform: `${hit.HIT} scale(1.08)` }, { transform: hit.RECOIL }], {
      duration: 200,
      easing: "cubic-bezier(.15, .7, .3, 1)",
    })
    slam(stage.banner, shot.said, hit.big ? "ko" : "hit", false)
    if (shot.damage > 0) {
      pop(layer, board, hit.foe, shot.damage)
      drain(board, hit.foe, lifeAfter(shot, hit.foe), hit.big ? 0 : 160, hit.big ? 40 : 60)
    }
    if (hit.big) knockout(layer, board, hit.foe)
  })
  if (!hit.big) at(beats.landAt + 400, () => dissolve(hit.shooter, hit.RECOIL))
}

function slam(banner: HTMLElement, said: string, tone: string, tear: boolean): void {
  if (said) banner.textContent = said
  banner.dataset.tone = tone
  animate(
    banner,
    stepped([
      { transform: "scale(1.6, .4)" },
      { transform: "scale(.9, 1.2)", offset: 0.33 },
      { transform: "scale(1.05, .95)", offset: 0.66 },
      { transform: "none" },
    ]),
    { duration: 160, fill: "none" },
  )
  if (tear)
    animate(banner, stepped([0, 8, -5, 2, 0].map((x, n) => ({ translate: `${x}px 0px`, offset: n / 4 }))), {
      duration: 160,
      fill: "none",
    })
}

function fuse(lift: number): Keyframe[] {
  const frames: Keyframe[] = []
  for (let index = 0; index <= 14; index++) {
    const reach = (index / 14) * 4
    const x = (index % 2 ? 1 : -1) * reach
    const y = ((index % 3) - 1) * reach * 0.6
    frames.push({
      transform: `translate(${x.toFixed(1)}px, ${(lift + y).toFixed(1)}px)`,
      filter: `brightness(${index % 2 ? 1.6 : 1})`,
      easing: "steps(1, end)",
    })
  }
  frames.push({ transform: `translate(0px, ${lift}px)`, filter: "brightness(1.8)" })
  return frames
}
