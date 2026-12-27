// @vitest-environment happy-dom
import { Application } from "@hotwired/stimulus"
import { afterEach, describe, expect, it } from "vitest"
import TabBarController from "./tab_bar_controller"
import TopBarSlotsController from "./top_bar_slots_controller"
import { askChromeElement } from "../lib/events"
import { serverTemplate } from "../lib/server_html"

const markup = `
  <header data-controller="top-bar-slots">
    <a class="top-bar__home" href="/">Home</a>
  </header>
  <nav data-controller="tab-bar">
    <a class="tab-bar__tab" href="/en/booster">Booster</a>
  </nav>`

let application: Application

async function connect(): Promise<void> {
  document.body.replaceChildren(serverTemplate(markup).content)
  application = new Application()
  application.register("top-bar-slots", TopBarSlotsController)
  application.register("tab-bar", TabBarController)
  application.start()
  await Promise.resolve()
}

afterEach(() => {
  application.stop()
  document.body.replaceChildren()
})

describe("top bar and tab bar answering the screens", () => {
  it("hands over the home link", async () => {
    await connect()
    expect(askChromeElement("gameble:home-link-requested")).toBe(document.querySelector(".top-bar__home"))
  })

  it("hands over the booster tab", async () => {
    await connect()
    expect(askChromeElement("gameble:booster-tab-requested")).toBe(document.querySelector(".tab-bar__tab"))
  })
})
