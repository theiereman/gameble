import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import finished from "../../../test/frontend_fixtures/daily_pixel_screen_finished.html?raw"
import oneMiss from "../../../test/frontend_fixtures/daily_pixel_screen_one_miss.html?raw"
import twoMisses from "../../../test/frontend_fixtures/daily_pixel_screen_two_misses.html?raw"
import { serverTemplate } from "../lib/server_html"
import { mount } from "../test/mount"
import DailyPixelController from "./daily_pixel_controller"
import DailyPixelFigureController from "./daily_pixel_figure_controller"
import DailyPixelSnapshotController from "./daily_pixel_snapshot_controller"

const controllers = {
  "daily-pixel": DailyPixelController,
  "daily-pixel-figure": DailyPixelFigureController,
  "daily-pixel-snapshot": DailyPixelSnapshotController,
}

const root = () => document.querySelector<HTMLElement>("section.daily-pixel")!
const frame = () => document.querySelector<HTMLElement>("turbo-frame#daily-pixel")!
const figures = () => [...document.querySelectorAll<HTMLElement>(".daily-pixel__figure")]
const digits = () => figures().map((figure) => figure.dataset.dailyPixelFigureTextValue)

async function settled() {
  await new Promise((resolve) => setTimeout(resolve, 0))
}

async function playTheSecondMiss() {
  const next = serverTemplate(twoMisses).content.querySelector("turbo-frame#daily-pixel")!
  frame().replaceChildren(...next.childNodes)
  await settled()
}

const animate = vi.fn()
const vibrate = vi.fn()

beforeEach(() => {
  animate.mockReset()
  vibrate.mockReset()
  HTMLElement.prototype.animate = animate as unknown as typeof HTMLElement.prototype.animate
  Object.defineProperty(navigator, "vibrate", { value: vibrate, configurable: true, writable: true })
  delete document.documentElement.dataset.motion
})

afterEach(() => {
  delete document.documentElement.dataset.motion
})

describe("the daily pixel screen on the server markup", () => {
  it("shows the five odds and does nothing before a miss", async () => {
    await mount(oneMiss, controllers)
    await settled()

    expect(figures()).toHaveLength(5)
    expect(animate).not.toHaveBeenCalled()
    expect(root().classList.contains("daily-pixel--shake")).toBe(false)
    expect(vibrate).not.toHaveBeenCalled()
  })

  it("rolls every changed figure down in orange, shakes and vibrates on a miss", async () => {
    await mount(oneMiss, controllers)
    await settled()
    const before = digits()

    await playTheSecondMiss()

    expect(digits()).not.toEqual(before)
    expect(animate).toHaveBeenCalled()
    expect(animate.mock.calls[0][1]).toMatchObject({ duration: 700 })
    expect(figures().some((figure) => figure.classList.contains("daily-pixel__figure--miss"))).toBe(true)
    expect(root().classList.contains("daily-pixel--shake")).toBe(true)
    expect(vibrate).toHaveBeenCalledOnce()
  })

  it("lets the orange go after its time and the shake after its own", async () => {
    vi.useFakeTimers()
    try {
      await mount(oneMiss, controllers)
      await vi.advanceTimersByTimeAsync(0)
      const next = serverTemplate(twoMisses).content.querySelector("turbo-frame#daily-pixel")!
      frame().replaceChildren(...next.childNodes)
      await vi.advanceTimersByTimeAsync(0)

      await vi.advanceTimersByTimeAsync(430)
      expect(root().classList.contains("daily-pixel--shake")).toBe(false)
      expect(figures().some((figure) => figure.classList.contains("daily-pixel__figure--miss"))).toBe(true)

      await vi.advanceTimersByTimeAsync(300)
      expect(figures().some((figure) => figure.classList.contains("daily-pixel__figure--miss"))).toBe(false)
    } finally {
      vi.useRealTimers()
    }
  })

  it("changes at once under reduced motion, keeping the orange, with no roll, shake or vibration", async () => {
    document.documentElement.dataset.motion = "reduced"
    await mount(oneMiss, controllers)
    await settled()
    const before = digits()

    await playTheSecondMiss()

    expect(digits()).not.toEqual(before)
    expect(animate).not.toHaveBeenCalled()
    expect(root().classList.contains("daily-pixel--shake")).toBe(false)
    expect(vibrate).not.toHaveBeenCalled()
    expect(figures().some((figure) => figure.classList.contains("daily-pixel__figure--miss"))).toBe(true)
  })

  it("does everything else when the browser has no vibration", async () => {
    Object.defineProperty(navigator, "vibrate", { value: undefined, configurable: true, writable: true })
    await mount(oneMiss, controllers)
    await settled()

    await playTheSecondMiss()

    expect(animate).toHaveBeenCalled()
    expect(root().classList.contains("daily-pixel--shake")).toBe(true)
    expect(figures().some((figure) => figure.classList.contains("daily-pixel__figure--miss"))).toBe(true)
  })

  it("opens and closes the help note on the i button", async () => {
    await mount(oneMiss, controllers)
    const button = document.querySelector<HTMLButtonElement>(".help-button")!
    const note = document.querySelector<HTMLElement>(".daily-pixel__note")!

    button.click()
    expect([note.hidden, button.getAttribute("aria-expanded")]).toEqual([false, "true"])

    button.click()
    expect([note.hidden, button.getAttribute("aria-expanded")]).toEqual([true, "false"])
  })

  it("keeps the board when its refresh finds no frame", async () => {
    await mount(oneMiss, controllers)
    const board = document.querySelector<HTMLElement>("turbo-frame#daily-pixel-board")!
    const missing = new CustomEvent("turbo:frame-missing", { bubbles: true, cancelable: true })

    board.dispatchEvent(missing)

    expect(missing.defaultPrevented).toBe(true)
  })

  it("refreshes the board at the next minute, from its own address", async () => {
    vi.useFakeTimers()
    try {
      await mount(oneMiss, controllers)
      await vi.advanceTimersByTimeAsync(0)
      const board = document.querySelector<HTMLElement>("turbo-frame#daily-pixel-board")!

      await vi.advanceTimersByTimeAsync(61_000)

      expect(board.getAttribute("src")).toBe("/en/daily-pixel")
    } finally {
      vi.useRealTimers()
    }
  })

  describe("when the dialog opens", () => {
    const board = () => document.querySelector<HTMLElement>("turbo-frame#daily-pixel-board")!
    const dialog = () => document.querySelector<HTMLDialogElement>("dialog")!

    async function mountInDialog() {
      await mount(`<dialog>${oneMiss}</dialog>`, controllers)
      await settled()
    }

    it("refreshes the board at once, and only the board", async () => {
      await mountInDialog()
      expect(board().getAttribute("src")).toBeNull()

      dialog().setAttribute("open", "")
      await settled()

      expect(board().getAttribute("src")).toBe("/en/daily-pixel")
      expect(frame().getAttribute("src")).toBeNull()
    })

    it("reloads the board again each time it opens, and not when it closes", async () => {
      await mountInDialog()
      const reload = vi.fn()
      Object.assign(board(), { reload })
      board().setAttribute("src", "/en/daily-pixel")

      dialog().setAttribute("open", "")
      await settled()
      dialog().removeAttribute("open")
      await settled()
      expect(reload).toHaveBeenCalledOnce()

      dialog().setAttribute("open", "")
      await settled()
      expect(reload).toHaveBeenCalledTimes(2)
    })
  })

  describe("keeping the open screen on today's puzzle and state", () => {
    const board = () => document.querySelector<HTMLElement>("turbo-frame#daily-pixel-board")!
    const screen = () => frame()
    const mark = () => board().querySelector<HTMLElement>("[data-puzzle]")!

    function loaded(puzzle: string, isFinished: boolean) {
      mark().dataset.puzzle = puzzle
      mark().dataset.finished = String(isFinished)
      board().dispatchEvent(new CustomEvent("turbo:frame-load", { bubbles: true }))
    }

    it("leaves the screen alone while the puzzle and the state are the same, so a typed answer stays", async () => {
      await mount(oneMiss, controllers)
      await settled()
      const puzzle = mark().dataset.puzzle!

      loaded(puzzle, false)

      expect(screen().getAttribute("src")).toBeNull()
    })

    it("reloads the whole screen when the board answers with another puzzle", async () => {
      await mount(oneMiss, controllers)
      await settled()

      loaded("tomorrow", false)

      expect(screen().getAttribute("src")).toBe("/en/daily-pixel")
    })

    it("reloads the whole screen, from its own address, when the game was finished elsewhere", async () => {
      await mount(oneMiss, controllers)
      await settled()
      const reload = vi.fn()
      Object.assign(screen(), { reload })
      screen().setAttribute("src", "/en/daily-pixel")

      loaded(mark().dataset.puzzle!, true)

      expect(reload).toHaveBeenCalledOnce()
    })

    it("reloads the whole screen when the board refresh finds no frame", async () => {
      await mount(oneMiss, controllers)
      await settled()

      board().dispatchEvent(new CustomEvent("turbo:frame-missing", { bubbles: true, cancelable: true }))

      expect(screen().getAttribute("src")).toBe("/en/daily-pixel")
    })

    it("keeps checking after the game ended, and moves to the next day's screen", async () => {
      vi.useFakeTimers()
      try {
        await mount(finished, controllers)
        await vi.advanceTimersByTimeAsync(0)
        expect(board().getAttribute("src")).toBeNull()

        await vi.advanceTimersByTimeAsync(61_000)
        expect(board().getAttribute("src")).toBe("/en/daily-pixel")

        loaded("tomorrow", false)
        expect(screen().getAttribute("src")).toBe("/en/daily-pixel")
      } finally {
        vi.useRealTimers()
      }
    })

    it("does not check while the page is hidden", async () => {
      vi.useFakeTimers()
      Object.defineProperty(document, "hidden", { value: true, configurable: true })
      try {
        await mount(finished, controllers)
        await vi.advanceTimersByTimeAsync(61_000)

        expect(board().getAttribute("src")).toBeNull()
      } finally {
        Object.defineProperty(document, "hidden", { value: false, configurable: true })
        vi.useRealTimers()
      }
    })
  })
})
