// @vitest-environment happy-dom
import { describe, expect, it, vi } from "vitest"
import gaugeHtml from "../../../test/frontend_fixtures/side_gauge.html?raw"
import { mount } from "../test/mount"
import SideGaugeController from "./side_gauge_controller"

describe("the landing's side gauge on the server markup", () => {
  it("scrolls to a marker's heading and moves the focus to it", async () => {
    await mount(gaugeHtml, { "side-gauge": SideGaugeController })
    const marker = document.querySelector<HTMLAnchorElement>('a[href="#landing-how"]')!
    const heading = document.body.appendChild(document.createElement("h2"))
    heading.id = "landing-how"
    heading.tabIndex = -1
    const scrolled = vi.fn()
    heading.scrollIntoView = scrolled
    const click = new MouseEvent("click", { bubbles: true, cancelable: true })

    marker.dispatchEvent(click)

    expect(click.defaultPrevented).toBe(true)
    expect(scrolled).toHaveBeenCalledOnce()
    expect(document.activeElement).toBe(heading)
  })
})
