// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import revealHtml from "../../../test/frontend_fixtures/lanes_board_reveal.html?raw"
import { forgetDraft } from "../lib/duel_lanes"
import { forgetWatched, planStage, type Step } from "../lib/duel_lanes_stage"
import { serverTemplate } from "../lib/server_html"
import { fakeCanvas } from "../test/fake_canvas"
import { fakeFetch } from "../test/fake_fetch"
import { useFakeTimers } from "../test/fake_timers"
import { mount, stopMounted } from "../test/mount"
import DuelLanesController from "./duel_lanes_controller"

const turn = {
  drops: 2,
  lanes: [
    { cards: 2, mine: 4, theirs: 0 },
    { cards: 1, mine: 10, theirs: 0 },
    { cards: 1, mine: 0, theirs: 1 },
  ],
  worn: true,
  out: true,
  drawn: 2,
}

const all = (selector: string) => Array.from(document.querySelectorAll<HTMLElement>(selector))
const one = (selector: string) => document.querySelector<HTMLElement>(selector)!
const board = () => one("#duel-board")
const staged = (selector = "") => all(`.lanes-board__table--staged ${selector}`)
const scores = () => all(".lanes-score__value").map((value) => value.textContent)
const lit = (side: string) => all(`.lanes-score__half--${side} .is-lit`).length
const shownFigures = () =>
  staged(".lanes-lane__figure")
    .filter((figure) => !figure.hidden)
    .map((figure) => figure.textContent)
const framed = () =>
  staged(".lanes-lane")
    .filter((lane) => !lane.querySelector<HTMLElement>(".lanes-lane__frame")!.hidden)
    .map((lane) => lane.dataset.lane)
const held = () => all("[data-stage-held]").length
const hand = () => all(".lanes-player__hand button")

const timeline = (reduced: boolean) => {
  const steps = planStage(turn, reduced)
  return (kind: Step["kind"], nth = 0) => steps.filter((step) => step.kind === kind)[nth].at
}

let elapsed = 0
const until = async (time: number) => {
  await vi.advanceTimersByTimeAsync(time - elapsed)
  elapsed = time
}

let calls: Request[] = []
let canvas: ReturnType<typeof fakeCanvas>

const start = async (html = revealHtml) => {
  await mount(html, { "duel-lanes": DuelLanesController })
}

beforeEach(() => {
  forgetDraft("TOKEN")
  forgetWatched("TOKEN")
  elapsed = 0
  useFakeTimers()
  canvas = fakeCanvas()
  calls = fakeFetch({ "POST /en/duels/TOKEN/seen": { status: 204 } }).calls
})
afterEach(() => {
  stopMounted()
  vi.restoreAllMocks()
  delete document.documentElement.dataset.motion
})

describe("a revealed turn on the server markup", () => {
  it("starts from the board before the reveal, the hand inert", async () => {
    await start()

    expect(board().hasAttribute("data-staging")).toBe(true)
    expect(one(".lanes-board__table").hidden).toBe(true)
    expect(shownFigures()).toEqual(["+10", "+10", "0"])
    expect(scores()).toEqual(["0", "0"])
    expect([lit("mine"), lit("theirs")]).toEqual([0, 0])
    expect(staged("[data-pending]")).toHaveLength(2)
    expect(held()).toBe(2)
    expect(one(".lanes-player__pile").textContent).toBe("DRAW PILE 4")
    expect(hand().every((button) => button.getAttribute("aria-disabled") === "true")).toBe(true)
    expect(one(".lanes-player__reveal").getAttribute("aria-disabled")).toBe("true")
  })

  it("reveals, strikes each lane, then wears, removes and draws, ending on the final board", async () => {
    const at = timeline(false)
    await start()

    await until(at("land", 1))
    expect(staged("[data-pending]")).toHaveLength(0)
    expect(shownFigures()).toEqual(["+4", "+10", "−1"])

    await until(at("hit", 0))
    expect(framed()).toEqual(["1"])
    expect(one(".lanes-stage__flash").hidden).toBe(false)

    await until(at("score", 1) + 400)
    expect(framed()).not.toContain("1")
    expect(scores()).toEqual(["0", "14"])
    expect(staged(".card__duel-value--worn")).toHaveLength(0)
    expect(staged("[data-out]")).toHaveLength(1)

    await until(at("wear") - 1)
    expect(scores()).toEqual(["1", "14"])
    expect(lit("mine")).toBe(13)
    expect(staged(".card__duel-value--worn")).toHaveLength(0)
    expect(staged(".is-out")).toHaveLength(0)

    await until(at("wear"))
    expect(staged(".card__duel-value--worn").length).toBeGreaterThan(0)
    expect(staged(".is-out")).toHaveLength(1)

    await until(at("leave"))
    expect(staged("[data-out]")).toHaveLength(0)
    expect(held()).toBe(2)

    await until(at("draw"))
    expect(held()).toBe(0)

    await until(at("end"))
    expect(staged()).toHaveLength(0)
    expect(board().hasAttribute("data-staging")).toBe(false)
    expect(one(".lanes-board__table").hidden).toBe(false)
    expect(all(".lanes-stage__flash, .lanes-score__side .lanes-score__pop")).toHaveLength(0)
    expect(all(".lanes-board__header .lanes-board__turn").map((label) => label.hidden)).toEqual([false])
    expect(scores()).toEqual(["1", "14"])
    expect(hand().some((button) => button.hasAttribute("aria-disabled"))).toBe(false)
  })

  it("throws squares at the impact, leaves three afterimages a card and flies a spark with its trail", async () => {
    const at = timeline(false)
    await start()
    const images = () => all(".lanes-stage__layer .lanes-stage__ghost:not([hidden])")

    await until(at("dash", 0))
    expect(images()).toHaveLength(3 * staged("[data-lane='1'] .lanes-card").length)

    await until(at("hit", 0) + 80)
    expect(images()).toHaveLength(0)
    expect(one(".lanes-stage__sparks").hidden).toBe(false)
    expect(canvas.fillRect).toHaveBeenCalled()

    await until(at("spark", 0))
    expect(all(".lanes-stage__spark--mine").map((square) => square.hidden)).toEqual([false, false, false])
  })

  it("keeps the other hand of the turn and hides its journal line until the cards are drawn", async () => {
    const at = timeline(false)
    await start()
    const names = (hand: Element) =>
      Array.from(hand.querySelectorAll("button"), (card) => card.getAttribute("aria-label"))
    const [settled, staged_] = all("#duel-board > .lanes-opponent [data-opponent-hand]")
    const row = one(".lanes-journal__row")

    expect(settled.hidden).toBe(true)
    expect(names(staged_)).not.toEqual(names(settled))
    expect(staged_.querySelector("button")!.getAttribute("aria-disabled")).toBe("true")
    expect(row.hidden).toBe(true)
    expect(one(".lanes-player__draw").hidden).toBe(true)

    await until(at("draw"))
    expect(settled.hidden).toBe(false)
    expect(staged_.hidden).toBe(true)
    expect(row.hidden).toBe(false)
    expect(one(".lanes-player__draw").hidden).toBe(false)

    await until(at("end"))
    expect(all("#duel-board > .lanes-opponent [data-opponent-hand]")).toEqual([settled])
  })

  it("posts the turn watched once and does not replay it in this page", async () => {
    const at = timeline(false)
    await start()
    await until(at("end") - 1)
    expect(calls).toHaveLength(0)

    await until(at("end"))
    expect(calls).toHaveLength(1)
    expect(await calls[0].text()).toBe("turn=1")

    await start()
    expect(board().hasAttribute("data-staging")).toBe(false)
  })

  it("shows nothing moving when motion is reduced, the scores jumping once a lane", async () => {
    document.documentElement.dataset.motion = "reduced"
    const at = timeline(true)
    const animate = vi.spyOn(Element.prototype, "animate")
    await start()

    expect(staged("[data-pending]")).toHaveLength(0)
    await until(at("frame", 0))
    expect(shownFigures()).toEqual(["+4", "+10", "−1"])
    expect(framed()).toEqual(["1"])
    expect(scores()).toEqual(["0", "4"])

    await until(at("frame", 1))
    expect(framed()).toEqual(["2"])
    expect(scores()).toEqual(["0", "14"])

    await until(at("end"))
    expect(animate).not.toHaveBeenCalled()
    expect(canvas.fillRect).not.toHaveBeenCalled()
    expect(scores()).toEqual(["1", "14"])
    expect(one(".lanes-board__table").hidden).toBe(false)
    expect(calls).toHaveLength(1)
  })

  it("makes a newer board wait for the staging to end", async () => {
    const at = timeline(false)
    await start()
    const stream = document.createElement("turbo-stream")
    stream.setAttribute("target", "duel-board")
    stream.append(serverTemplate(revealHtml.replace(/data-move-number="\d+"/, 'data-move-number="99"')))
    const render = vi.fn<(stream: Element) => Promise<void>>(async () => {})
    const detail = { newStream: stream, render }
    document.body.dispatchEvent(new CustomEvent("turbo:before-stream-render", { detail, bubbles: true }))

    const rendered = detail.render(stream)
    await until(at("wear"))
    expect(render).not.toHaveBeenCalled()

    await until(at("end"))
    await rendered
    expect(render).toHaveBeenCalled()
  })

  it("restores the final board and marks nothing watched when left", async () => {
    await start()
    const left = board()
    await until(timeline(false)("hit", 0))

    left.remove()
    await Promise.resolve()
    await until(20_000)

    expect(left.hasAttribute("data-staging")).toBe(false)
    expect(left.querySelector(".lanes-board__table--staged, .lanes-stage__layer")).toBeNull()
    expect(left.querySelector<HTMLElement>(".lanes-board__table")!.hidden).toBe(false)
    expect(Array.from(left.querySelectorAll(".lanes-score__value"), (value) => value.textContent)).toEqual(["1", "14"])
    expect(calls).toHaveLength(0)

    await start()
    expect(board().hasAttribute("data-staging")).toBe(true)
  })

  it("restores the board before Turbo caches it", async () => {
    await start()

    document.dispatchEvent(new Event("turbo:before-cache"))

    expect(board().hasAttribute("data-staging")).toBe(false)
    expect(staged()).toHaveLength(0)
  })
})
