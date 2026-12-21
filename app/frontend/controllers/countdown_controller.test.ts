// @vitest-environment happy-dom
import { describe, expect, it, vi } from "vitest"
import chipHtml from "../../../test/frontend_fixtures/packs_chip.html?raw"
import { fakeFetch } from "../test/fake_fetch"
import { useFakeTimers } from "../test/fake_timers"
import { fakeTurbo } from "../test/fake_turbo"
import { mount } from "../test/mount"
import CountdownController from "./countdown_controller"

const STREAM = '<turbo-stream action="replace" target="packs-chip"></turbo-stream>'
const clock = () => document.querySelector(".packs-chip__clock")?.textContent

describe("the top bar chip's countdown away from the hub, on the server markup", () => {
  it("fetches the chip alone at zero, with no page visit", async () => {
    useFakeTimers()
    const { calls } = fakeFetch({
      "GET /en/packs-chip": { headers: { "Content-Type": "text/vnd.turbo-stream.html" }, body: STREAM },
    })
    const turbo = fakeTurbo()
    await mount(chipHtml, { countdown: CountdownController })
    expect(clock()).toBe("00:05")

    await vi.advanceTimersByTimeAsync(4000)
    expect(clock()).toBe("00:01")
    expect(calls).toHaveLength(0)

    await vi.advanceTimersByTimeAsync(3000)

    expect(calls).toHaveLength(1)
    expect(turbo.renderStreamMessage).toHaveBeenCalledExactlyOnceWith(STREAM)
    expect(turbo.visit).not.toHaveBeenCalled()
  })

  it("shows the true time when its screen comes back, without fetching twice", async () => {
    useFakeTimers()
    const { calls } = fakeFetch({
      "GET /en/packs-chip": { headers: { "Content-Type": "text/vnd.turbo-stream.html" }, body: STREAM },
    })
    fakeTurbo()
    await mount(chipHtml, { countdown: CountdownController })

    await vi.advanceTimersByTimeAsync(4000)
    window.dispatchEvent(new CustomEvent("gameble:screen-shown"))
    expect(clock()).toBe("00:01")

    await vi.advanceTimersByTimeAsync(3000)
    window.dispatchEvent(new CustomEvent("gameble:screen-shown"))
    expect(calls).toHaveLength(1)
  })
})
