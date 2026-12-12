// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import resultHtml from "../../../test/frontend_fixtures/lanes_board_result.html?raw"
import { forgetDraft } from "../lib/duel_lanes"
import { forgetWatched } from "../lib/duel_lanes_stage"
import { fakeCanvas } from "../test/fake_canvas"
import { fakeFetch } from "../test/fake_fetch"
import { useFakeTimers } from "../test/fake_timers"
import { mount, stopMounted } from "../test/mount"
import DuelLanesController from "./duel_lanes_controller"

const STAGING_MS = 20_000

const one = (selector: string) => document.querySelector<HTMLElement>(selector)!
const board = () => one("#duel-board")
const heading = () => one("#lanes-result-heading")
const flash = () => one("[data-result-flash]")
const burst = () => one("[data-result-sparks]")

const start = () => mount(resultHtml, { "duel-lanes": DuelLanesController })

beforeEach(() => {
  forgetDraft("TOKEN")
  forgetWatched("TOKEN")
  useFakeTimers()
  fakeCanvas()
  fakeFetch({ "POST /en/duels/TOKEN/seen": { status: 204 } })
})
afterEach(() => {
  stopMounted()
  vi.restoreAllMocks()
  delete document.documentElement.dataset.motion
})

describe("the result after the last turn, on the server markup", () => {
  it("waits for the turn to play, then takes its place with the heading focused, a flash and a burst", async () => {
    await start()
    expect(board().dataset.result).toBe("pending")
    expect(board().hasAttribute("data-staging")).toBe(true)

    while (board().hasAttribute("data-staging")) await vi.advanceTimersByTimeAsync(10)

    expect(board().dataset.result).toBe("shown")
    expect(document.activeElement).toBe(heading())
    expect(flash().hidden).toBe(false)
    expect(burst().hidden).toBe(false)

    await vi.advanceTimersByTimeAsync(STAGING_MS)
    expect(flash().hidden).toBe(true)
    expect(burst().hidden).toBe(true)
  })

  it("counts both scores up to the figures the server drew", async () => {
    const figures = () => [...document.querySelectorAll(".lanes-result__figure")].map((figure) => figure.textContent)
    await start()
    const final = figures()

    while (board().hasAttribute("data-staging")) await vi.advanceTimersByTimeAsync(10)
    expect(figures()).not.toEqual(final)

    await vi.advanceTimersByTimeAsync(STAGING_MS)
    expect(figures()).toEqual(final)
  })

  it("appears with no flash or burst when motion is reduced", async () => {
    document.documentElement.dataset.motion = "reduced"
    const animate = vi.spyOn(Element.prototype, "animate")
    await start()

    await vi.advanceTimersByTimeAsync(STAGING_MS)

    expect(board().dataset.result).toBe("shown")
    expect(document.activeElement).toBe(heading())
    expect(flash().hidden).toBe(true)
    expect(burst().hidden).toBe(true)
    expect(animate).not.toHaveBeenCalled()
  })

  it("is there at once, still, on a turn this page has already played", async () => {
    await start()
    await vi.advanceTimersByTimeAsync(STAGING_MS)
    stopMounted()

    await start()

    expect(board().dataset.result).toBe("shown")
    expect(board().hasAttribute("data-staging")).toBe(false)
    expect(document.activeElement).toBe(heading())
    expect(flash().hidden).toBe(true)
  })
})
