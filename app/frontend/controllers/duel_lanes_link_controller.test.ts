// @vitest-environment happy-dom
import { beforeEach, describe, expect, it, vi } from "vitest"
import turnHtml from "../../../test/frontend_fixtures/lanes_board_turn.html?raw"
import { useFakeTimers } from "../test/fake_timers"
import { fakeTurbo } from "../test/fake_turbo"
import { mount } from "../test/mount"
import DuelLanesLinkController from "./duel_lanes_link_controller"

const section = (board: string) => `<section data-controller="duel-lanes-link"
  data-action="offline@window->duel-lanes-link#goOffline online@window->duel-lanes-link#goOnline">
  <turbo-cable-stream-source></turbo-cable-stream-source>${board}</section>`

const own = () => document.querySelector<HTMLElement>("[data-duel-lanes-link-target=own]")!
const friend = () => document.querySelector<HTMLElement>("[data-duel-lanes-link-target=friend]")!
const seconds = (line: HTMLElement) => line.querySelector(".lanes-score__left")!.textContent
const stream = () => document.querySelector("turbo-cable-stream-source")!
const observed = () => Promise.resolve()
const lost = vi.fn()
let turbo: ReturnType<typeof fakeTurbo>

const start = async () => {
  await mount(section(turnHtml), { "duel-lanes-link": DuelLanesLinkController })
  window.addEventListener("duel-lanes-link:lost", lost)
}

describe("the connection lines on the server markup", () => {
  beforeEach(() => {
    useFakeTimers()
    turbo = fakeTurbo()
    lost.mockReset()
  })

  it("counts the friend's seconds down to 0", async () => {
    await start()

    expect(seconds(friend())).toBe("60 s")
    vi.advanceTimersByTime(2000)
    expect(seconds(friend())).toBe("58 s")
    vi.advanceTimersByTime(90_000)
    expect(seconds(friend())).toBe("0 s")
  })

  it("replaces the friend's line with the player's own offline, then refreshes the page on return", async () => {
    await start()
    expect(own().hidden).toBe(true)

    window.dispatchEvent(new Event("offline"))
    vi.advanceTimersByTime(3000)

    expect(own().hidden).toBe(false)
    expect(seconds(own())).toBe("57 s")
    expect(friend().hidden).toBe(true)
    expect(lost).toHaveBeenCalledTimes(1)
    expect(turbo.visit).not.toHaveBeenCalled()

    window.dispatchEvent(new Event("online"))

    expect(own().hidden).toBe(true)
    expect(friend().hidden).toBe(false)
    expect(turbo.visit).toHaveBeenCalledWith(window.location.href, { action: "replace" })
  })

  it("holds the loss of a stream that had connected, not of one still connecting", async () => {
    await start()

    stream().setAttribute("connected", "")
    await observed()
    expect(own().hidden).toBe(true)
    stream().removeAttribute("connected")
    await observed()
    expect(own().hidden).toBe(false)
    stream().setAttribute("connected", "")
    await observed()

    expect(own().hidden).toBe(true)
    expect(turbo.visit).toHaveBeenCalledTimes(1)
  })

  it("repaints a line the board brought back while the connection is lost", async () => {
    await start()
    window.dispatchEvent(new Event("offline"))
    vi.advanceTimersByTime(5000)

    const board = document.querySelector("#duel-board")!
    board.replaceWith(board.cloneNode(true))
    await observed()

    expect(own().hidden).toBe(false)
    expect(seconds(own())).toBe("55 s")
  })
})
