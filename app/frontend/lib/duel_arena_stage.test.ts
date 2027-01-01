// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { serverTemplate } from "./server_html"
import { BoardEffects } from "./duel_arena_effects"
import { OPENING_MS } from "./duel_arena_ending"
import { TurnStage } from "./duel_arena_stage"

const slot = (side: string, number: number, arrived = false) =>
  `<div class="arena-slot" data-side="${side}" data-slot="${number}"${arrived ? " data-arrived" : ""}><span class="arena-slot__card"></span></div>`

const board = () => {
  document.body.replaceChildren(
    serverTemplate(`<div class="arena">${slot("theirs", 2, true)}${slot("mine", 2)}</div>`).content,
  )
  return document.querySelector<HTMLElement>(".arena")!
}

const mark = (kind: string, data: Record<string, number>) =>
  serverTemplate(
    `<span class="arena-mark" data-kind="${kind}" ${Object.entries(data)
      .map(([name, value]) => `data-${name}="${value}"`)
      .join(" ")}></span>`,
  ).content

const stand = (figures: object) =>
  JSON.stringify({ attack: 1, defence: 5, full: 5, base: 1, shifts: [], end: null, ...figures })

const numbered = (side: string, figures: object) => {
  const slot = document.querySelector<HTMLElement>(`.arena-slot[data-side="${side}"]`)!
  slot.dataset.stand = stand(figures)
  slot
    .querySelector(".arena-slot__card")!
    .append(
      serverTemplate(
        '<span class="arena-card"><span class="arena-ribbon arena-ribbon--attack"><b></b></span><span class="arena-ribbon arena-ribbon--life"><b></b></span></span>',
      ).content,
    )
  return () => slot.querySelector(".arena-ribbon--life > b")!.textContent
}

const track = (lead: number) =>
  `<div class="arena-track" data-lead="${lead}" data-full="100" aria-valuemax="100"><span class="arena-track__lead"></span></div>`

const watched = (root: HTMLElement) => {
  const effects = new BoardEffects(root)
  return {
    effects,
    strike: vi.spyOn(effects, "strike"),
    hurt: vi.spyOn(effects, "hurt"),
    through: vi.spyOn(effects, "through"),
    crumble: vi.spyOn(effects, "crumble"),
    slam: vi.spyOn(effects, "slam"),
    points: vi.spyOn(effects.lead, "points"),
  }
}

const ARRIVED = 460
const LANDS = 240
const FALLS = 555
const SETTLES = 720
const NEXT_ROUND = 580

const classes = (side: string) => document.querySelector(`.arena-slot[data-side="${side}"]`)!.classList

describe("the playback of a revealed turn on the board", () => {
  beforeEach(() => vi.useFakeTimers())
  afterEach(() => vi.useRealTimers())

  it("lets two cards facing each other meet halfway", () => {
    const root = board()
    const { effects, strike } = watched(root)
    new TurnStage(root, undefined, effects).play()

    vi.advanceTimersByTime(ARRIVED)

    expect(classes("mine")).toContain("arena-slot--strike")
    expect(classes("theirs")).toContain("arena-slot--strike")
    expect(strike.mock.calls.map(([blow]) => blow.clash)).toEqual([true, true])
  })

  it("takes the beats a board rendered again already played as done, without playing them twice", () => {
    new TurnStage(board(), undefined).play(300)

    expect([...classes("theirs")]).toEqual(expect.arrayContaining(["arena-slot--landed", "arena-slot--still"]))
  })

  it("lets a board held back render once the playback ends", async () => {
    const stage = new TurnStage(board(), undefined)
    const length = stage.play()
    let rendered = false
    void stage.done.then(() => (rendered = true))

    vi.advanceTimersByTime(length)
    await Promise.resolve()

    expect(rendered).toBe(true)
    expect(document.querySelector(".arena")!.classList).toContain("arena--replayed")
  })

  it("lands an arriving card once its back has flown to the slot, then leaves it free to strike", () => {
    const root = board()
    const { effects, slam } = watched(root)
    new TurnStage(root, undefined, effects).play()

    vi.advanceTimersByTime(264)
    expect(classes("theirs")).not.toContain("arena-slot--landed")
    vi.advanceTimersByTime(1)
    expect(classes("theirs")).toContain("arena-slot--landed")
    expect(slam).toHaveBeenCalledOnce()
  })

  it("unlocks the slots this turn opens only once the playback ends", () => {
    const root = board()
    root.querySelector('[data-side="mine"]')!.setAttribute("data-opening", "")
    const length = new TurnStage(root, undefined).play()

    vi.advanceTimersByTime(length - 1)
    expect(classes("mine")).not.toContain("arena-slot--unlocked")
    vi.advanceTimersByTime(1)
    expect(classes("mine")).toContain("arena-slot--unlocked")
  })

  it("lets a card killed in a strike crumble right after it, before the end of the turn", () => {
    const root = board()
    root.querySelector('[data-side="mine"] > .arena-slot__card')!.classList.add("arena-slot__fallen")
    root.querySelector('[data-side="mine"]')!.append(mark("out", { by: 2 }))
    const { effects, crumble } = watched(root)
    const length = new TurnStage(root, undefined, effects).play()
    const ghost = () => root.querySelector(".arena-slot__fallen")!.classList

    vi.advanceTimersByTime(ARRIVED + FALLS - 1)
    expect(ghost()).not.toContain("arena-slot__card--gone")
    vi.advanceTimersByTime(1)
    expect(ghost()).toContain("arena-slot__card--gone")
    expect(crumble).toHaveBeenCalledOnce()
    expect(ARRIVED + FALLS).toBeLessThan(length - SETTLES)
  })

  it("lets a card that lost what held it up fall as the turn settles", () => {
    const root = board()
    root.querySelector('[data-side="mine"] > .arena-slot__card')!.classList.add("arena-slot__fallen")
    root.querySelector('[data-side="mine"]')!.append(mark("out", {}))
    const length = new TurnStage(root, undefined).play()

    vi.advanceTimersByTime(length - SETTLES - 1)
    expect(root.querySelector(".arena-slot__fallen")!.classList).not.toContain("arena-slot__card--gone")
    vi.advanceTimersByTime(1)
    expect(root.querySelector(".arena-slot__fallen")!.classList).toContain("arena-slot__card--gone")
  })

  it("strikes only with the columns the end of the duel let through", () => {
    document.body.replaceChildren(
      serverTemplate(
        `<div class="arena" data-struck="2">${[1, 2].map((at) => slot("mine", at) + slot("theirs", at)).join("")}</div>`,
      ).content,
    )
    const root = document.querySelector<HTMLElement>(".arena")!
    const { effects, strike } = watched(root)
    const length = new TurnStage(root, undefined, effects).play()

    vi.advanceTimersByTime(length)

    expect(strike.mock.calls.map(([blow]) => blow.from.dataset.slot)).toEqual(["1", "1"])
  })

  it("sends the plans' points to the bar before the strikes", () => {
    const root = board()
    root.append(serverTemplate(track(6)).content)
    root.querySelector('[data-side="mine"]')!.append(mark("plan", { amount: 6 }))
    const { effects, points, strike } = watched(root)
    new TurnStage(root, { lead: 0, goal: 100, full: 100 }, effects).play()

    vi.advanceTimersByTime(ARRIVED)
    expect(points.mock.calls).toEqual([[root.querySelector('[data-side="mine"]'), "mine", 6]])
    vi.advanceTimersByTime(300 + 6 * 34)
    expect(root.querySelector(".arena-track__lead")!.textContent).toBe("6")
    expect(strike).not.toHaveBeenCalled()
  })

  it("sends what a fallen survivor earns to the bar as it falls, not as the turn settles", () => {
    const root = board()
    root.append(serverTemplate(track(2)).content)
    root.querySelector('[data-side="mine"] > .arena-slot__card')!.classList.add("arena-slot__fallen")
    root.querySelector('[data-side="mine"]')!.append(mark("out", { by: 2 }), mark("bonus", { by: 2, amount: 2 }))
    const { effects, points } = watched(root)
    const length = new TurnStage(root, { lead: 0, goal: 100, full: 100 }, effects).play()

    vi.advanceTimersByTime(ARRIVED + FALLS + 90)
    expect(points.mock.calls).toEqual([[root.querySelector('[data-side="mine"]'), "mine", 2]])
    vi.advanceTimersByTime(length)
    expect(points).toHaveBeenCalledOnce()
  })

  it("breaks up the beaten side on a win, and opens the result only once it is over", () => {
    const root = board()
    root.append(serverTemplate('<section class="arena-result" data-outcome="win"></section>').content)
    const { effects, crumble } = watched(root)
    const conquer = vi.spyOn(effects, "conquer")
    const length = new TurnStage(root, undefined, effects).play()

    vi.advanceTimersByTime(length - 1)
    expect(conquer).toHaveBeenCalledOnce()
    expect(crumble).not.toHaveBeenCalled()
    expect(root.classList).not.toContain("arena--replayed")
    vi.advanceTimersByTime(1)
    expect([...root.classList]).toEqual(expect.arrayContaining(["arena--replayed", "arena--conquered"]))
  })

  it("blows the whole board up on a defeat, and opens the result only once it is over", () => {
    const root = board()
    root.append(serverTemplate('<section class="arena-result" data-outcome="loss"></section>').content)
    const { effects, crumble } = watched(root)
    const shatter = vi.spyOn(effects, "shatter")
    const length = new TurnStage(root, undefined, effects).play()

    vi.advanceTimersByTime(length - 1)
    expect(shatter).toHaveBeenCalledOnce()
    expect(crumble).not.toHaveBeenCalled()
    expect(root.classList).not.toContain("arena--replayed")
    vi.advanceTimersByTime(1)
    expect([...root.classList]).toEqual(expect.arrayContaining(["arena--replayed", "arena--shattered"]))
  })

  it("shows a card at the defence it arrived with, then takes each hit off as it lands", () => {
    const root = board()
    const defence = numbered("theirs", { end: { attack: 1, defence: 3, full: 5 } })
    root.querySelector('[data-side="theirs"]')!.append(mark("hit", { by: 2, amount: 2 }))
    new TurnStage(root, undefined).play()

    expect(defence()).toBe("5")
    vi.advanceTimersByTime(ARRIVED + LANDS - 1)
    expect(defence()).toBe("5")
    vi.advanceTimersByTime(1)
    expect(defence()).toBe("3")
  })

  it("shifts a card's numbers with the power that changes them, and ends on the board's own", () => {
    const root = board()
    const defence = numbered("mine", {
      shifts: [{ cause: 3, attack: 0, defence: 2, full: 2 }],
      end: { attack: 1, defence: 6, full: 7 },
    })
    root.querySelector('[data-side="mine"]')!.append(mark("power", { cause: 3, amount: 0 }))
    const length = new TurnStage(root, undefined).play()

    vi.advanceTimersByTime(ARRIVED + 500)
    expect(defence()).toBe("7")
    vi.advanceTimersByTime(length)
    expect(defence()).toBe("6")
  })

  it("clears a boost before the card strikes, so its lunge plays", () => {
    const root = board()
    root
      .querySelector('[data-side="mine"]')!
      .append(mark("power", { cause: 3, amount: 0 }), mark("boost", { cause: 3 }))
    new TurnStage(root, undefined).play()

    vi.advanceTimersByTime(ARRIVED + 500)
    expect(classes("mine")).toContain("arena-slot--boosted")
    vi.advanceTimersByTime(1000)
    expect(classes("mine")).toContain("arena-slot--strike")
    expect(classes("mine")).not.toContain("arena-slot--boosted")
  })

  it("lets a card a power killed and brought back strike with the others", () => {
    const root = board()
    root.querySelector('[data-side="mine"]')!.append(mark("out", { cause: 3 }), mark("revive", { cause: 3 }))
    new TurnStage(root, undefined).play()

    vi.advanceTimersByTime(ARRIVED)
    expect(classes("mine")).toContain("arena-slot--strike")
  })

  it("sends a blow through a struck slot only when no card stands in it", () => {
    const root = board()
    root.querySelector('[data-side="theirs"] > .arena-slot__card')!.remove()
    const { effects, through } = watched(root)
    new TurnStage(root, undefined, effects).play()

    vi.advanceTimersByTime(ARRIVED + LANDS)

    expect(through.mock.calls).toEqual([[root.querySelector('[data-side="theirs"]')]])
  })

  describe("when the edge kills a card before its own column strikes", () => {
    const edgeKill = () => {
      document.body.replaceChildren(
        serverTemplate(`<div class="arena">${slot("mine", 0)}${slot("mine", 1)}${slot("theirs", 1)}${track(8)}</div>`)
          .content,
      )
      const root = document.querySelector<HTMLElement>(".arena")!
      const killed = root.querySelector<HTMLElement>('[data-side="theirs"]')!
      killed.querySelector(".arena-slot__card")!.classList.add("arena-slot__fallen")
      killed.append(mark("hit", { by: 0, amount: 6 }), mark("overflow", { by: 0, amount: 2 }), mark("out", { by: 0 }))
      root.querySelector('[data-side="mine"][data-slot="1"]')!.append(mark("points", { amount: 6 }))
      return root
    }
    const NEXT_STRIKE = 815

    it("crumbles it at once, and lets the card facing it strike an empty slot", () => {
      const root = edgeKill()
      const { effects, through } = watched(root)
      new TurnStage(root, undefined, effects).play()

      vi.advanceTimersByTime(FALLS)
      expect(root.querySelector(".arena-slot__fallen")!.classList).toContain("arena-slot__card--gone")
      vi.advanceTimersByTime(NEXT_STRIKE - FALLS)
      expect(classes("theirs")).not.toContain("arena-slot--strike")
      expect(root.querySelector('[data-side="mine"][data-slot="1"]')!.classList).toContain("arena-slot--strike")
      vi.advanceTimersByTime(LANDS)
      expect(through).toHaveBeenCalledOnce()
    })

    it("sends the damage past its life from it to the bar, before the next strike", () => {
      const root = edgeKill()
      const { effects, points } = watched(root)
      new TurnStage(root, { lead: 0, goal: 100, full: 100 }, effects).play()
      const lead = () => root.querySelector(".arena-track__lead")!.textContent

      vi.advanceTimersByTime(FALLS + 89)
      expect(points).not.toHaveBeenCalled()
      vi.advanceTimersByTime(1)
      expect(points.mock.calls).toEqual([[root.querySelector('[data-side="theirs"]'), "mine", 2]])
      expect(lead()).toBe("")
      vi.advanceTimersByTime(300 + 34)
      expect(lead()).toBe("2")
    })
  })

  it("lets an edge card strike, then the card it struck hit it back, before either falls", () => {
    const edge = slot("mine", 0).replace("arena-slot", "arena-slot arena-slot--edge")
    document.body.replaceChildren(serverTemplate(`<div class="arena">${edge}${slot("theirs", 1)}</div>`).content)
    const root = document.querySelector<HTMLElement>(".arena")!
    const [mine, theirs] = ["mine", "theirs"].map((side) => root.querySelector<HTMLElement>(`[data-side="${side}"]`)!)
    for (const fallen of root.querySelectorAll(".arena-slot__card")) fallen.classList.add("arena-slot__fallen")
    mine.append(mark("hit", { by: 1, amount: 6 }), mark("out", { by: 1 }))
    theirs.append(mark("hit", { by: 0, amount: 5 }), mark("out", { by: 0 }), mark("riposte", {}))
    const { effects, hurt, strike } = watched(root)
    new TurnStage(root, undefined, effects).play()

    vi.advanceTimersByTime(LANDS)
    expect(hurt.mock.calls).toEqual([[theirs, 5, false]])
    expect(strike.mock.calls.map(([blow]) => blow.from)).toEqual([mine])
    vi.advanceTimersByTime(NEXT_ROUND - LANDS)
    expect(strike.mock.calls.map(([blow]) => blow.from)).toEqual([mine, theirs])
    expect(theirs.querySelector('[data-kind="riposte"]')!.classList).toContain("arena-mark--shown")
    vi.advanceTimersByTime(LANDS)
    expect(hurt).toHaveBeenLastCalledWith(mine, 6, true)
    expect(root.querySelector(".arena-slot__card--gone")).toBeNull()
    vi.advanceTimersByTime(FALLS - LANDS)
    expect(root.querySelectorAll(".arena-slot__card--gone")).toHaveLength(2)
  })

  it("lets a card that strikes twice land two blows of its attack, the card facing it striking once", () => {
    const root = board()
    const [mine, theirs] = ["mine", "theirs"].map((side) => root.querySelector<HTMLElement>(`[data-side="${side}"]`)!)
    mine.dataset.twice = "true"
    const defence = numbered("theirs", { defence: 12, full: 12 })
    theirs.append(mark("hit", { by: 2, amount: 10 }))
    mine.append(mark("hit", { by: 2, amount: 3 }))
    const { effects, hurt, strike } = watched(root)
    new TurnStage(root, undefined, effects).play()

    vi.advanceTimersByTime(ARRIVED + LANDS)
    expect(defence()).toBe("7")
    vi.advanceTimersByTime(NEXT_ROUND)
    expect(defence()).toBe("2")
    expect(strike.mock.calls.map(([blow]) => blow.from)).toEqual([theirs, mine, mine])
    expect(classes("mine")).toContain("arena-slot--strike")
    expect(hurt.mock.calls.filter(([slot]) => slot === mine)).toEqual([[mine, 3, false]])
  })

  it("scores an empty slot in two halves for a card that strikes twice", () => {
    const root = board()
    root.append(serverTemplate(track(10)).content)
    const [mine, theirs] = ["mine", "theirs"].map((side) => root.querySelector<HTMLElement>(`[data-side="${side}"]`)!)
    theirs.querySelector(".arena-slot__card")!.remove()
    mine.dataset.twice = "true"
    mine.append(mark("points", { amount: 10 }))
    const { effects, points } = watched(root)
    const length = new TurnStage(root, { lead: 0, goal: 100, full: 100 }, effects).play()

    vi.advanceTimersByTime(length)
    expect(points.mock.calls).toEqual([
      [theirs, "mine", 5],
      [theirs, "mine", 5],
    ])
  })

  it("closes the ends of the bar in as the turn settles, when the lead that wins has shrunk", () => {
    const root = board()
    root.append(serverTemplate(track(12).replace('aria-valuemax="100"', 'aria-valuemax="80"')).content)
    const { effects } = watched(root)
    const tighten = vi.spyOn(effects.lead, "tighten")
    const length = new TurnStage(root, { lead: 12, goal: 90, full: 100 }, effects).play()
    const bar = root.querySelector(".arena-track")!

    vi.advanceTimersByTime(length - SETTLES)
    expect(bar.classList).toContain("arena-track--goal-9")
    vi.advanceTimersByTime(SETTLES)
    expect(tighten).toHaveBeenCalledOnce()
    expect(bar.className).toMatch(/--goal-8(?!.*--goal-9)/)
  })

  it("gives a card a strike killed its full life back as it revives", () => {
    const root = board()
    const defence = numbered("mine", { end: { attack: 1, defence: 4, full: 5 } })
    root
      .querySelector('[data-side="mine"]')!
      .append(mark("hit", { by: 2, amount: 6 }), mark("out", { by: 2 }), mark("revive", {}))
    new TurnStage(root, undefined).play()

    vi.advanceTimersByTime(ARRIVED + LANDS)
    expect(defence()).toBe("0")
    vi.advanceTimersByTime(FALLS - LANDS)
    expect(defence()).toBe("5")
  })

  it("moves the bar by one as each point of a strike reaches it, then ends on the final lead", () => {
    const root = board()
    root.querySelector('[data-side="theirs"] > .arena-slot__card')!.remove()
    root.querySelector('[data-side="mine"]')!.append(mark("points", { amount: 6 }))
    root.append(serverTemplate(track(10)).content)
    const length = new TurnStage(root, { lead: -2, goal: 100, full: 100 }).play()
    const lead = () => root.querySelector(".arena-track__lead")!.textContent

    expect(lead()).toBe("2")
    vi.advanceTimersByTime(ARRIVED + LANDS + 110 + 299)
    expect(lead()).toBe("2")
    vi.advanceTimersByTime(1)
    expect(lead()).toBe("1")
    vi.advanceTimersByTime(5 * 34)
    expect(lead()).toBe("4")
    expect(root.querySelector(".arena-track")!.classList).toContain("arena-track--ahead")
    vi.advanceTimersByTime(length)
    expect(lead()).toBe("10")
  })

  it("plays a power: its card flares, then the units it summons land and the cards it hurts take the hit", () => {
    const root = board()
    root.querySelector('[data-side="mine"]')!.append(mark("power", { cause: 3, amount: 0 }))
    root.querySelector('[data-side="theirs"]')!.append(mark("hit", { cause: 3, amount: 2 }))
    const { effects, hurt } = watched(root)
    new TurnStage(root, undefined, effects).play()

    vi.advanceTimersByTime(ARRIVED + 10)
    expect(classes("mine")).toContain("arena-slot--powering")
    expect(hurt).not.toHaveBeenCalled()
    vi.advanceTimersByTime(500)
    expect(hurt.mock.calls).toEqual([[root.querySelector('[data-side="theirs"]'), 2, false]])
  })

  it("opens the result again when the rating comes while it opens, and leaves it alone once it is open", () => {
    const root = board()
    const window = '<div class="arena-result__window"></div>'
    root.append(serverTemplate(`<section class="arena-result" data-outcome="win">${window}</section>`).content)
    const { effects } = watched(root)
    const opening = vi.spyOn(effects.layer, "move")
    const stage = new TurnStage(root, undefined, effects)
    stage.finish()
    const once = opening.mock.calls.length

    stage.reopenResult()
    expect(opening).toHaveBeenCalledTimes(once * 2)

    vi.advanceTimersByTime(OPENING_MS)
    opening.mockClear()
    stage.reopenResult()
    expect(opening).not.toHaveBeenCalled()
  })
})
