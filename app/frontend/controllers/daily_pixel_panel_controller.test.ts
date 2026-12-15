import { describe, expect, it, vi } from "vitest"
import panel from "../../../test/frontend_fixtures/daily_pixel_hub_panel.html?raw"
import { mount } from "../test/mount"
import DailyPixelPanelController from "./daily_pixel_panel_controller"

const controllers = { "daily-pixel-panel": DailyPixelPanelController }
const frame = () => document.querySelector<HTMLElement>("turbo-frame#daily-pixel-panel")!

async function mountWithDialog() {
  await mount(`${panel}<dialog id="daily-pixel-modal"></dialog>`, controllers)
  return document.getElementById("daily-pixel-modal")!
}

describe("the hub panel", () => {
  it("loads its state again when the puzzle dialog closes", async () => {
    const dialog = await mountWithDialog()

    dialog.dispatchEvent(new Event("close"))

    expect(frame().getAttribute("src")).toBe("/fr/daily-pixel/panel")
  })

  it("reloads the frame it already loaded from", async () => {
    const dialog = await mountWithDialog()
    const reload = vi.fn()
    Object.assign(frame(), { reload })
    frame().setAttribute("src", "/fr/daily-pixel/panel")

    dialog.dispatchEvent(new Event("close"))

    expect(reload).toHaveBeenCalledOnce()
  })

  it("does nothing before the dialog closes", async () => {
    await mountWithDialog()

    expect(frame().getAttribute("src")).toBeNull()
  })

  it("puts the focus back on the link of the refreshed panel, unless the player went elsewhere", async () => {
    const dialog = await mountWithDialog()
    dialog.dispatchEvent(new Event("close"))

    frame().dispatchEvent(new CustomEvent("turbo:frame-load", { bubbles: true }))

    expect(document.activeElement).toBe(document.querySelector("a.hub-linked__link"))
  })

  it("does not take the focus from another element", async () => {
    const dialog = await mountWithDialog()
    const other = document.createElement("button")
    document.body.append(other)
    other.focus()
    dialog.dispatchEvent(new Event("close"))

    frame().dispatchEvent(new CustomEvent("turbo:frame-load", { bubbles: true }))

    expect(document.activeElement).toBe(other)
  })
})
