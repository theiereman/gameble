// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it } from "vitest"
import chartTab from "../../../test/frontend_fixtures/brotherhood_tab_chart.html?raw"
import { serverTemplate } from "../lib/server_html"
import { mount } from "../test/mount"
import FrameFocusController from "./frame_focus_controller"

const frame = () => document.getElementById("brotherhood-tab")!
const inventoryTab = () => document.querySelector<HTMLAnchorElement>("nav.tabs a.tabs__tab")!
const keepPage = (event: Event) => event.preventDefault()

const click = (element: Element) => element.dispatchEvent(new MouseEvent("click", { bubbles: true, cancelable: true }))

const swapIn = (html: string) => {
  const fresh = serverTemplate(html).content.querySelector("turbo-frame")!
  frame().replaceChildren(...Array.from(fresh.childNodes))
  frame().dispatchEvent(new Event("turbo:frame-load", { bubbles: true }))
}

describe("the focus across a frame's switch, on La Confrérie's tabs", () => {
  beforeEach(async () => {
    document.addEventListener("click", keepPage)
    await mount(chartTab, { "frame-focus": FrameFocusController })
  })

  afterEach(() => document.removeEventListener("click", keepPage))

  it("puts the focus on the now-current tab of the group that was clicked", () => {
    inventoryTab().focus()
    click(inventoryTab())

    swapIn(chartTab)

    expect(document.activeElement).toBe(document.querySelector("nav.tabs .tabs__tab--current"))
  })

  it("leaves the focus alone when the frame reloads for something else than one of its switches", () => {
    click(document.querySelector(".tabs__panel")!)

    swapIn(chartTab)

    expect(document.activeElement).toBe(document.body)
  })

  it("leaves the focus alone when a nested frame loads", () => {
    click(inventoryTab())
    const nested = document.querySelector("#brotherhood-tab turbo-frame")!
    nested.dispatchEvent(new Event("turbo:frame-load", { bubbles: true }))

    expect(document.activeElement).toBe(document.body)
  })
})
