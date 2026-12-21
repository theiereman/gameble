// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { TurnStage } from "./duel_arena_stage"

const slot = (side: string, number: number, arrived = false) =>
  `<div class="arena-slot" data-side="${side}" data-slot="${number}"${arrived ? " data-arrived" : ""}><span class="arena-slot__card"></span></div>`

const board = () => {
  document.body.innerHTML = `<div class="arena">${slot("theirs", 2, true)}${slot("mine", 2)}</div>`
  return document.querySelector<HTMLElement>(".arena")!
}

const classes = (side: string) => document.querySelector(`.arena-slot[data-side="${side}"]`)!.classList

describe("the playback of a revealed turn on the board", () => {
  beforeEach(() => vi.useFakeTimers())
  afterEach(() => vi.useRealTimers())

  it("lets two cards facing each other meet halfway", () => {
    new TurnStage(board(), undefined).play()

    vi.advanceTimersByTime(520 + 450)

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
})
