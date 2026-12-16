// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import screenHtml from "../../../test/frontend_fixtures/direction_screen.html?raw"
import { SHOWN_KEY } from "../lib/direction_screen"
import { useFakeTimers } from "../test/fake_timers"
import { fakeTurbo } from "../test/fake_turbo"
import { mount, stopMounted } from "../test/mount"
import DirectionScreenController from "./direction_screen_controller"

const screen = (): HTMLElement => document.querySelector("#direction-communication")!
const text = (): HTMLElement => document.querySelector(".direction-screen__text")!
const utc = (hour: number, minute = 0, second = 0): number => Date.UTC(2026, 11, 16, hour, minute, second)

async function mountScreen(fresh: boolean): Promise<void> {
  const html = screenHtml.replace(
    /data-direction-screen-fresh-value="\w+"/,
    `data-direction-screen-fresh-value="${fresh}"`,
  )
  await mount(html, { "direction-screen": DirectionScreenController })
}

function refreshingTurbo() {
  const turbo = fakeTurbo()
  const refresh = vi.fn()
  Object.assign(turbo.session, { refresh })
  return refresh
}

function newMessage(fresh: boolean): void {
  screen().setAttribute("data-direction-screen-fresh-value", String(fresh))
  screen().setAttribute("data-direction-screen-screen-value", "next_message:1797422400")
}

beforeEach(() => {
  useFakeTimers()
  vi.setSystemTime(utc(11, 59, 50))
  localStorage.clear()
  delete document.documentElement.dataset.motion
  vi.spyOn(Math, "random").mockReturnValue(0)
})

afterEach(() => {
  stopMounted()
  vi.useRealTimers()
  vi.restoreAllMocks()
})

describe("a message new to the player in its window, on the server markup", () => {
  it("types itself, then shows the whole text and remembers it", async () => {
    refreshingTurbo()
    await mountScreen(true)

    expect(screen().classList.contains("is-typing")).toBe(true)
    expect(text().style.getPropertyValue("--direction-done")).toBe("0px")

    await vi.advanceTimersByTimeAsync(800)
    expect(screen().classList.contains("is-typing")).toBe(true)

    await vi.advanceTimersByTimeAsync(1000)
    expect(screen().classList.contains("is-typing")).toBe(false)
    expect(text().style.getPropertyValue("--direction-done")).toBe("")
    expect(text().textContent).toContain("founders' expeditions")
  })

  it("is shown whole at once when the browser already showed it", async () => {
    refreshingTurbo()
    localStorage.setItem(SHOWN_KEY, "founders_expeditions_journey:1797400800")

    await mountScreen(true)

    expect(screen().classList.contains("is-typing")).toBe(false)
  })

  it("is not typed twice for the same window after a reload", async () => {
    refreshingTurbo()
    await mountScreen(true)
    await vi.advanceTimersByTimeAsync(2000)

    await mountScreen(true)

    expect(screen().classList.contains("is-typing")).toBe(false)
  })
})

describe("a message the server renders as already read", () => {
  it("is shown whole, with no typing", async () => {
    refreshingTurbo()
    await mountScreen(false)

    expect(screen().classList.contains("is-typing")).toBe(false)
  })
})

describe("reduced motion", () => {
  it("shows the final state at once, then changes without the break-up", async () => {
    const refresh = refreshingTurbo()
    document.documentElement.dataset.motion = "reduced"
    await mountScreen(true)
    expect(screen().classList.contains("is-typing")).toBe(false)

    await vi.advanceTimersByTimeAsync(10_000)

    expect(screen().classList.contains("is-breaking")).toBe(false)
    expect(refresh).toHaveBeenCalledOnce()
  })
})

describe("the window changing while the hub is open", () => {
  it("refreshes the hub at the boundary plus the delay, after the text breaks up", async () => {
    const refresh = refreshingTurbo()
    await mountScreen(false)

    await vi.advanceTimersByTimeAsync(9_000)
    expect(refresh).not.toHaveBeenCalled()
    expect(screen().classList.contains("is-breaking")).toBe(false)

    await vi.advanceTimersByTimeAsync(1_000)
    expect(screen().classList.contains("is-breaking")).toBe(true)
    expect(refresh).not.toHaveBeenCalled()

    await vi.advanceTimersByTimeAsync(500)
    expect(refresh).toHaveBeenCalledExactlyOnceWith(document.baseURI, { method: "morph", scroll: "preserve" })
  })

  it("adds up to thirty seconds so players do not all arrive together", async () => {
    const refresh = refreshingTurbo()
    vi.spyOn(Math, "random").mockReturnValue(0.5)
    await mountScreen(false)

    await vi.advanceTimersByTimeAsync(24_000)
    expect(screen().classList.contains("is-breaking")).toBe(false)

    await vi.advanceTimersByTimeAsync(1_500)
    expect(refresh).toHaveBeenCalledOnce()
  })

  it("types the next message in once the refresh has put it on the page", async () => {
    refreshingTurbo()
    await mountScreen(false)
    await vi.advanceTimersByTimeAsync(10_000)

    newMessage(true)
    await vi.advanceTimersByTimeAsync(0)

    expect(screen().classList.contains("is-breaking")).toBe(false)
    expect(screen().classList.contains("is-typing")).toBe(true)
  })

  it("lifts the break-up if the refresh brings nothing new", async () => {
    refreshingTurbo()
    await mountScreen(false)

    await vi.advanceTimersByTimeAsync(10_000 + 500 + 5_000)

    expect(screen().classList.contains("is-breaking")).toBe(false)
  })

  it("plans the following window from the one just reached", async () => {
    const refresh = refreshingTurbo()
    await mountScreen(false)

    await vi.advanceTimersByTimeAsync(10_000 + 500)
    await vi.advanceTimersByTimeAsync(6 * 60 * 60 * 1000)

    expect(refresh).toHaveBeenCalledTimes(2)
  })
})

describe("a Turbo morph", () => {
  it("leaves the state classes of the screen and its text alone, and nothing else", async () => {
    refreshingTurbo()
    await mountScreen(true)
    const morph = (target: Element, attributeName: string): boolean => {
      const event = new CustomEvent("turbo:before-morph-attribute", {
        bubbles: true,
        cancelable: true,
        detail: { attributeName },
      })
      target.dispatchEvent(event)
      return event.defaultPrevented
    }

    expect(morph(screen(), "class")).toBe(true)
    expect(morph(text(), "style")).toBe(true)
    expect(morph(screen(), "data-direction-screen-screen-value")).toBe(false)
    expect(morph(document.querySelector(".direction-screen__time")!, "class")).toBe(false)
  })
})

describe("coming back to the tab", () => {
  function leaveAndReturn(minutes: number): void {
    Object.defineProperty(document, "hidden", { configurable: true, value: true })
    document.dispatchEvent(new Event("visibilitychange"))
    vi.setSystemTime(Date.now() + minutes * 60 * 1000)
    Object.defineProperty(document, "hidden", { configurable: true, value: false })
    document.dispatchEvent(new Event("visibilitychange"))
  }

  it("thickens the interference for half a second after more than ten minutes, with no retyping", async () => {
    refreshingTurbo()
    await mountScreen(false)

    leaveAndReturn(11)
    expect(screen().classList.contains("is-jolting")).toBe(true)
    expect(screen().classList.contains("is-typing")).toBe(false)

    await vi.advanceTimersByTimeAsync(500)
    expect(screen().classList.contains("is-jolting")).toBe(false)
  })

  it("does nothing after a short absence", async () => {
    refreshingTurbo()
    await mountScreen(false)

    leaveAndReturn(5)

    expect(screen().classList.contains("is-jolting")).toBe(false)
  })
})
