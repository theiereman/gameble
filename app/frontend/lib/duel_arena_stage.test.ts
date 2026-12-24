// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { serverTemplate } from "./server_html"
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
        '<span class="arena-card"><span class="arena-card__stat--attack"></span><span class="arena-card__left"></span><span class="arena-card__full" hidden></span></span>',
      ).content,
    )
  return () => {
    const full = slot.querySelector(".arena-card__full")!
    return slot.querySelector(".arena-card__left")!.textContent + (full.hasAttribute("hidden") ? "" : full.textContent)
  }
}

const classes = (side: string) => document.querySelector(`.arena-slot[data-side="${side}"]`)!.classList

describe("the playback of a revealed turn on the board", () => {
  beforeEach(() => vi.useFakeTimers())
  afterEach(() => vi.useRealTimers())

  it("lets two cards facing each other meet halfway", () => {
    new TurnStage(board(), undefined).play()

    vi.advanceTimersByTime(520)

    expect(classes("mine")).toContain("arena-slot--clash")
    expect(classes("theirs")).toContain("arena-slot--clash")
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

  it("lands an arriving card once, then leaves it free to strike", () => {
    new TurnStage(board(), undefined).play()

    vi.advanceTimersByTime(10)
    expect(classes("theirs")).toContain("arena-slot--landing")
    vi.advanceTimersByTime(500)
    expect(classes("theirs")).not.toContain("arena-slot--landing")
    expect(classes("theirs")).toContain("arena-slot--landed")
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

  it("lets a card killed in a strike fall right after it, before the end of the turn", () => {
    const root = board()
    root.querySelector('[data-side="mine"] > .arena-slot__card')!.classList.add("arena-slot__fallen")
    root.querySelector('[data-side="mine"]')!.append(mark("out", { by: 2 }))
    const length = new TurnStage(root, undefined).play()
    const ghost = () => root.querySelector(".arena-slot__fallen")!.classList

    vi.advanceTimersByTime(520 + 1030)
    expect(ghost()).not.toContain("arena-slot__fallen--gone")
    vi.advanceTimersByTime(30)
    expect(ghost()).toContain("arena-slot__fallen--gone")
    expect(520 + 1060).toBeLessThan(length - 1300)
  })

  it("lets a card that lost what held it up fall as the turn settles", () => {
    const root = board()
    root.querySelector('[data-side="mine"] > .arena-slot__card')!.classList.add("arena-slot__fallen")
    root.querySelector('[data-side="mine"]')!.append(mark("out", {}))
    const length = new TurnStage(root, undefined).play()

    vi.advanceTimersByTime(length - 1301)
    expect(root.querySelector(".arena-slot__fallen")!.classList).not.toContain("arena-slot__fallen--gone")
    vi.advanceTimersByTime(1)
    expect(root.querySelector(".arena-slot__fallen")!.classList).toContain("arena-slot__fallen--gone")
  })

  it("shows a card at the defence it arrived with, then takes each hit off as it lands", () => {
    const root = board()
    const defence = numbered("theirs", { end: { attack: 1, defence: 3, full: 5 } })
    root.querySelector('[data-side="theirs"]')!.append(mark("hit", { by: 2, amount: 2 }))
    new TurnStage(root, undefined).play()

    expect(defence()).toBe("5")
    vi.advanceTimersByTime(520 + 499)
    expect(defence()).toBe("5")
    vi.advanceTimersByTime(1)
    expect(defence()).toBe("3/5")
  })

  it("shifts a card's numbers with the power that changes them, and ends on the board's own", () => {
    const root = board()
    const defence = numbered("mine", {
      shifts: [{ cause: 3, attack: 0, defence: 2, full: 2 }],
      end: { attack: 1, defence: 6, full: 7 },
    })
    root.querySelector('[data-side="mine"]')!.append(mark("power", { cause: 3, amount: 0 }))
    const length = new TurnStage(root, undefined).play()

    vi.advanceTimersByTime(520 + 500)
    expect(defence()).toBe("7")
    vi.advanceTimersByTime(length)
    expect(defence()).toBe("6/7")
  })

  it("clears a boost before the card strikes, so its lunge plays", () => {
    const root = board()
    root
      .querySelector('[data-side="mine"]')!
      .append(mark("power", { cause: 3, amount: 0 }), mark("boost", { cause: 3 }))
    new TurnStage(root, undefined).play()

    vi.advanceTimersByTime(520 + 500)
    expect(classes("mine")).toContain("arena-slot--boosted")
    vi.advanceTimersByTime(1000)
    expect(classes("mine")).toContain("arena-slot--strike")
    expect(classes("mine")).not.toContain("arena-slot--boosted")
  })

  it("lets a card a power killed and brought back strike with the others", () => {
    const root = board()
    root.querySelector('[data-side="mine"]')!.append(mark("out", { cause: 3 }), mark("revive", { cause: 3 }))
    new TurnStage(root, undefined).play()

    vi.advanceTimersByTime(520)
    expect(classes("mine")).toContain("arena-slot--strike")
  })

  it("blasts a struck slot only when no card stands in it", () => {
    const root = board()
    root.querySelector('[data-side="theirs"] > .arena-slot__card')!.remove()
    new TurnStage(root, undefined).play()

    vi.advanceTimersByTime(520 + 500)

    expect(classes("theirs")).toContain("arena-slot--blasted")
    expect(classes("mine")).not.toContain("arena-slot--blasted")
  })

  describe("when the edge kills a card before its own column strikes", () => {
    const edgeKill = () => {
      document.body.replaceChildren(
        serverTemplate(
          `<div class="arena">${slot("mine", 0)}${slot("mine", 1)}${slot("theirs", 1)}
           <div class="arena-track" aria-valuenow="8" aria-valuemax="100"><span class="arena-track__cart"><span class="arena-track__lead"></span></span></div></div>`,
        ).content,
      )
      const root = document.querySelector<HTMLElement>(".arena")!
      const killed = root.querySelector<HTMLElement>('[data-side="theirs"]')!
      killed.querySelector(".arena-slot__card")!.classList.add("arena-slot__fallen")
      killed.append(mark("hit", { by: 0, amount: 6 }), mark("overflow", { by: 0, amount: 2 }), mark("out", { by: 0 }))
      root.querySelector('[data-side="mine"][data-slot="1"]')!.append(mark("points", { amount: 6 }))
      return root
    }

    it("shatters it at once, and lets the card facing it strike an empty slot", () => {
      const root = edgeKill()
      new TurnStage(root, undefined).play()

      vi.advanceTimersByTime(1040)
      expect(root.querySelector(".arena-slot__fallen")!.classList).toContain("arena-slot__fallen--gone")
      vi.advanceTimersByTime(1440 + 880 - 1040)
      expect(classes("theirs")).not.toContain("arena-slot--strike")
      expect(root.querySelector('[data-side="mine"][data-slot="1"]')!.classList).toContain("arena-slot--strike")
      vi.advanceTimersByTime(500)
      expect(classes("theirs")).toContain("arena-slot--blasted")
    })

    it("sends the damage past its life from it into the cart, before the next strike", () => {
      const root = edgeKill()
      new TurnStage(root, { lead: 0, goal: 100 }).play()
      const lead = () => root.querySelector(".arena-track__lead")!.textContent
      const excess = root.querySelector('[data-kind="overflow"]')!.classList

      vi.advanceTimersByTime(500 + 419)
      expect(excess).not.toContain("arena-mark--flying")
      vi.advanceTimersByTime(1)
      expect(excess).toContain("arena-mark--flying")
      expect(root.querySelector('[data-kind="hit"]')!.classList).not.toContain("arena-mark--shown")
      expect(lead()).toBe("")
      vi.advanceTimersByTime(1050)
      expect(lead()).toBe("2")
      expect(root.querySelector('[data-side="mine"][data-slot="1"]')!.classList).not.toContain("arena-slot--strike")
    })
  })

  it("lets an edge card strike, then takes back the hit of the card it struck, which kills it", () => {
    const edge = slot("mine", 4).replace("arena-slot", "arena-slot arena-slot--edge")
    document.body.replaceChildren(serverTemplate(`<div class="arena">${edge}${slot("theirs", 3)}</div>`).content)
    const root = document.querySelector<HTMLElement>(".arena")!
    root.querySelector('[data-side="mine"] > .arena-slot__card')!.classList.add("arena-slot__fallen")
    root.querySelector('[data-side="mine"]')!.append(mark("hit", { by: 3, amount: 6 }), mark("out", { by: 3 }))
    new TurnStage(root, undefined).play()

    vi.advanceTimersByTime(1440 + 499)
    expect(classes("mine")).toContain("arena-slot--strike")
    expect(classes("mine")).not.toContain("arena-slot--struck")
    vi.advanceTimersByTime(1)
    expect(classes("mine")).toContain("arena-slot--struck")
    vi.advanceTimersByTime(540)
    expect(root.querySelector(".arena-slot__fallen")!.classList).toContain("arena-slot__fallen--gone")
  })

  it("sends what fatigue costs from the pile into the cart as the turn settles", () => {
    const root = board()
    root.append(
      serverTemplate(
        `<div data-side="theirs" class="arena-pile"></div>
         <div class="arena-track" aria-valuenow="3" aria-valuemax="100"><span class="arena-track__cart"><span class="arena-track__lead"></span></span></div>`,
      ).content,
    )
    root.querySelector(".arena-pile")!.append(mark("fatigue", { amount: 3 }))
    const length = new TurnStage(root, { lead: 0, goal: 100 }).play()

    vi.advanceTimersByTime(length - 1300)
    expect(root.querySelector('[data-kind="fatigue"]')!.classList).toContain("arena-mark--flying")
    vi.advanceTimersByTime(560)
    expect(root.querySelector(".arena-track__lead")!.textContent).toBe("3")
  })

  it("gives a card a strike killed its full life back as it revives", () => {
    const root = board()
    const defence = numbered("mine", { end: { attack: 1, defence: 4, full: 5 } })
    root
      .querySelector('[data-side="mine"]')!
      .append(mark("hit", { by: 2, amount: 6 }), mark("out", { by: 2 }), mark("revive", {}))
    new TurnStage(root, undefined).play()

    vi.advanceTimersByTime(520 + 500)
    expect(defence()).toBe("0/5")
    vi.advanceTimersByTime(540)
    expect(defence()).toBe("5")
  })

  it("sends each strike's points flying into the cart, which rolls as they land, then lands on the final lead", () => {
    const root = board()
    root.querySelector('[data-side="theirs"] > .arena-slot__card')!.remove()
    root
      .querySelector('[data-side="mine"]')!
      .append(serverTemplate('<span class="arena-mark" data-kind="points" data-amount="6"></span>').content)
    root.append(
      serverTemplate(
        '<div class="arena-track" aria-valuenow="10" aria-valuemax="100"><span class="arena-track__cart"><span class="arena-track__lead"></span></span></div>',
      ).content,
    )
    const length = new TurnStage(root, { lead: -2, goal: 100 }).play()
    const lead = () => root.querySelector(".arena-track__lead")!.textContent

    expect(lead()).toBe("2")
    vi.advanceTimersByTime(520 + 500)
    expect(root.querySelector('[data-kind="points"]')!.classList).toContain("arena-mark--flying")
    expect(lead()).toBe("2")
    vi.advanceTimersByTime(560)
    expect(lead()).toBe("4")
    expect(root.querySelector(".arena-track")!.classList).toEqual(
      expect.objectContaining({ value: expect.stringMatching(/arena-track--ahead.*arena-track--shoved/) }),
    )
    vi.advanceTimersByTime(length)
    expect(lead()).toBe("10")
  })

  it("plays a power: its card flares, then the units it summons land and the cards it hurts shake", () => {
    const root = board()
    root.querySelector('[data-side="mine"]')!.append(mark("power", { cause: 3, amount: 0 }))
    root.querySelector('[data-side="theirs"]')!.append(mark("hit", { cause: 3, amount: 0 }))
    new TurnStage(root, undefined).play()

    vi.advanceTimersByTime(520 + 10)
    expect(classes("mine")).toContain("arena-slot--powering")
    expect(classes("theirs")).not.toContain("arena-slot--struck")
    vi.advanceTimersByTime(500)
    expect(classes("theirs")).toContain("arena-slot--struck")
    expect(root.querySelector('[data-kind="hit"]')!.classList).toContain("arena-mark--shown")
  })

  it.each([
    ["a card lands", 230, true, true, "arena-mat--jolted"],
    ["a strike hits a card", 500, false, true, "arena-mat--jolted"],
    ["a strike hits an empty slot", 500, false, false, "arena-mat--quaked"],
  ])("jolts the mat when %s", (_, at, arriving, standing, jolt) => {
    const root = board()
    if (!arriving) root.querySelector("[data-arrived]")!.removeAttribute("data-arrived")
    if (!standing) root.querySelector('[data-side="theirs"] > .arena-slot__card')!.remove()
    const mat = serverTemplate('<div class="arena-mat"></div>').content.firstElementChild!
    mat.append(...root.children)
    root.append(mat)
    new TurnStage(root, undefined).play()

    vi.advanceTimersByTime(at - 1)
    expect(mat.classList).not.toContain(jolt)
    vi.advanceTimersByTime(1)
    expect(mat.classList).toContain(jolt)
  })
})
