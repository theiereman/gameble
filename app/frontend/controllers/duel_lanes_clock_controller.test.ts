// @vitest-environment happy-dom
import { beforeEach, describe, expect, it, vi } from "vitest"
import turnHtml from "../../../test/frontend_fixtures/lanes_board_turn.html?raw"
import { useFakeTimers } from "../test/fake_timers"
import { mount } from "../test/mount"
import DuelLanesClockController from "./duel_lanes_clock_controller"

const clock = () => document.querySelector<HTMLElement>(".lanes-clock")!
const figure = () => clock().querySelector(".lanes-clock__seconds")!.textContent
const expired = vi.fn()

const start = async (seconds: number) => {
  const html = turnHtml.replace(
    'data-duel-lanes-clock-seconds-value="45"',
    `data-duel-lanes-clock-seconds-value="${seconds}"`,
  )
  document.addEventListener("duel-lanes-clock:expired", expired)
  await mount(html, { "duel-lanes-clock": DuelLanesClockController })
}

describe("the turn clock on the server markup", () => {
  beforeEach(() => {
    useFakeTimers()
    expired.mockReset()
  })

  it("never shows more than the cap while the server's deadline is further away", async () => {
    await start(56)

    expect(figure()).toBe("45 s")
    vi.advanceTimersByTime(11_000)
    expect(figure()).toBe("45 s")
    vi.advanceTimersByTime(1000)
    expect(figure()).toBe("44 s")
  })

  it("counts down, turns to alert from 10 seconds and says once that the time is out", async () => {
    await start(12)

    vi.advanceTimersByTime(1000)
    expect(figure()).toBe("11 s")
    expect(clock().hasAttribute("data-alert")).toBe(false)
    vi.advanceTimersByTime(1000)
    expect(clock().hasAttribute("data-alert")).toBe(true)
    expect(clock().style.getPropertyValue("--clock-left")).toBe(String(10 / 45))
    expect(expired).not.toHaveBeenCalled()

    vi.advanceTimersByTime(30_000)

    expect(figure()).toBe("0 s")
    expect(expired).toHaveBeenCalledTimes(1)
  })

  it("says it later, not while connecting, when it is already out", async () => {
    await start(0)

    expect(figure()).toBe("0 s")
    expect(expired).not.toHaveBeenCalled()
    vi.advanceTimersByTime(1)
    expect(expired).toHaveBeenCalledTimes(1)
  })
})
