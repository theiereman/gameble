// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import {
  aimWith,
  canShoot,
  choose,
  EXPOSED,
  IMPACT_CAP,
  idle,
  impactBeats,
  incomingMoveNumber,
  isAiming,
  isDrag,
  isPresence,
  isStale,
  knockedOut,
  SETTLE_MS,
  shotOf,
  sideHit,
  targetAt,
  targetField,
  tapOn,
  type Shot,
} from "./duel"
import { serverTemplate } from "./server_html"

describe("tapping", () => {
  const own = { side: "mine", index: "1", front: true }
  const foe = { side: "theirs", index: "2", front: true }

  it("picks a shooter, then lets it go on a second tap", () => {
    expect(tapOn(idle, own)).toEqual(aimWith("1"))
    expect(tapOn(aimWith("1"), own)).toBe(idle)
  })

  it("aims the shooter at a front card, never at a covered one or without a shooter", () => {
    expect(tapOn(aimWith("1"), foe)).toEqual(choose(aimWith("1"), "2"))
    expect(tapOn(aimWith("1"), { ...foe, front: false })).toEqual(aimWith("1"))
    expect(tapOn(idle, foe)).toEqual(idle)
  })
})

describe("dragging", () => {
  it("is a drag only past the slop", () => {
    expect(isDrag({ x: 0, y: 0 }, { x: 3, y: 3 })).toBe(false)
    expect(isDrag({ x: 0, y: 0 }, { x: 0, y: 12 })).toBe(true)
  })

  it("finds the target under the pointer, or none", () => {
    const boxes = [
      { token: "0", left: 0, top: 0, right: 50, bottom: 80 },
      { token: "2", left: 60, top: 0, right: 110, bottom: 80 },
    ]
    expect(targetAt(boxes, { x: 70, y: 10 })).toBe("2")
    expect(targetAt(boxes, { x: 55, y: 10 })).toBeNull()
  })
})

describe("the impact", () => {
  const shot = (over: Partial<Shot>): Shot => ({
    byMe: true,
    card: "1",
    target: "0",
    hit: true,
    damage: 3,
    riposte: 0,
    mineLife: 20,
    theirsLife: 18,
    said: "",
    ...over,
  })

  it("never lasts past its cap, for any shot", () => {
    for (const byMe of [true, false]) {
      for (const hit of [true, false]) {
        for (const life of [0, 5]) {
          const beats = impactBeats(shot({ byMe, hit, riposte: 2, mineLife: life, theirsLife: life }))
          expect(beats.end + SETTLE_MS).toBeLessThanOrEqual(IMPACT_CAP)
        }
      }
    }
  })

  it("aims the other side's shot first, and lands every beat in order", () => {
    expect(impactBeats(shot({})).aim).toBe(0)
    const theirs = impactBeats(shot({ byMe: false, hit: false, riposte: 2 }))
    expect(theirs.aim).toBeGreaterThan(0)
    expect(theirs.hitAt).toBeLessThan(theirs.landAt)
    expect(theirs.landAt).toBeLessThan(theirs.riposteAt)
    expect(theirs.riposteAt).toBeLessThan(theirs.end)
  })

  it("knocks out only when the side hit falls to zero", () => {
    expect(knockedOut(shot({ theirsLife: 0 }))).toBe(true)
    expect(knockedOut(shot({}))).toBe(false)
    expect(knockedOut(shot({ hit: false, riposte: 3, mineLife: 0 }))).toBe(true)
    expect(knockedOut(shot({ hit: false, riposte: 0, mineLife: 0 }))).toBe(false)
    expect(impactBeats(shot({ theirsLife: 0 })).koAt).not.toBeNull()
    expect(impactBeats(shot({})).koAt).toBeNull()
  })

  it("names the side that was hit", () => {
    expect(sideHit(shot({}))).toBe("theirs")
    expect(sideHit(shot({ hit: false }))).toBe("mine")
    expect(sideHit(shot({ byMe: false }))).toBe("mine")
    expect(sideHit(shot({ byMe: false, hit: false }))).toBe("theirs")
  })

  it("reads the shot of a stream's board", () => {
    const stream = document.createElement("turbo-stream")
    stream.append(
      serverTemplate(
        '<span data-shot data-by-me="false" data-card="2" data-target="x" data-hit="false" data-damage="0" data-riposte="4" data-mine-life="9" data-theirs-life="20" data-said="Miss · riposte −4"></span>',
      ),
    )
    expect(shotOf(stream)).toEqual({
      byMe: false,
      card: "2",
      target: "x",
      hit: false,
      damage: 0,
      riposte: 4,
      mineLife: 9,
      theirsLife: 20,
      said: "Miss · riposte −4",
    })
    expect(shotOf(document.createElement("turbo-stream"))).toBeNull()
  })
})

describe("aiming", () => {
  it("starts idle and aims with a hand card", () => {
    expect(isAiming(idle)).toBe(false)
    expect(isAiming(aimWith("2"))).toBe(true)
  })

  it("chooses a target only while aiming, and shoots once both are chosen", () => {
    expect(choose(idle, "1")).toEqual(idle)
    expect(canShoot(aimWith("2"))).toBe(false)
    expect(canShoot(choose(aimWith("2"), "1"))).toBe(true)
  })

  it("switching the shooter drops the target", () => {
    expect(aimWith("3")).toEqual({ card: "3", target: null })
  })

  it("sends no target for an exposed side", () => {
    expect(targetField(EXPOSED)).toBe("")
    expect(targetField("4")).toBe("4")
    expect(targetField(null)).toBe("")
  })
})

describe("stale boards", () => {
  it("drops a board that is not newer than the one shown", () => {
    expect(isStale(5, 4)).toBe(true)
    expect(isStale(5, 5)).toBe(true)
    expect(isStale(5, 6)).toBe(false)
  })

  it("reads the move number of a stream's board", () => {
    const stream = document.createElement("turbo-stream")
    stream.append(serverTemplate('<div id="duel-board" data-duel-move-number-value="7"></div>'))
    expect(incomingMoveNumber(stream)).toBe(7)
    expect(incomingMoveNumber(document.createElement("turbo-stream"))).toBeNull()
  })

  it("tells a presence stream from a board stream", () => {
    const stream = document.createElement("turbo-stream")
    stream.setAttribute("target", "duel-board")
    expect(isPresence(stream)).toBe(false)
    stream.setAttribute("target", "duel-presence")
    expect(isPresence(stream)).toBe(true)
  })
})
