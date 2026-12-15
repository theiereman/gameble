import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { mount } from "../test/mount"
import DailyPixelOpenerController from "./daily_pixel_opener_controller"

const html = `
  <a id="entry" href="/en/daily-pixel" data-controller="daily-pixel-opener" data-daily-pixel-opener-dialog-value="daily-pixel-modal" data-action="daily-pixel-opener#open">Daily Pixel</a>
  <dialog id="daily-pixel-modal"></dialog>
`

function phone(matches: boolean) {
  vi.stubGlobal(
    "matchMedia",
    vi.fn(() => ({ matches, addEventListener: vi.fn(), removeEventListener: vi.fn() })),
  )
}

function click() {
  const event = new MouseEvent("click", { bubbles: true, cancelable: true })
  document.getElementById("entry")!.dispatchEvent(event)
  return event
}

describe("the daily pixel entry", () => {
  beforeEach(() => {
    HTMLDialogElement.prototype.showModal = vi.fn()
  })

  afterEach(() => {
    vi.unstubAllGlobals()
  })

  it("opens the modal over the page on a wide screen", async () => {
    phone(false)
    await mount(html, { "daily-pixel-opener": DailyPixelOpenerController })

    const event = click()

    expect(event.defaultPrevented).toBe(true)
    expect(HTMLDialogElement.prototype.showModal).toHaveBeenCalledOnce()
  })

  it("lets the link go to the screen on a phone", async () => {
    phone(true)
    await mount(html, { "daily-pixel-opener": DailyPixelOpenerController })

    const event = click()

    expect(event.defaultPrevented).toBe(false)
    expect(HTMLDialogElement.prototype.showModal).not.toHaveBeenCalled()
  })
})
