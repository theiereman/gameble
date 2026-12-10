// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import badgeHtml from "../../../test/frontend_fixtures/tab_capsules.html?raw"
import { dispatchGameble } from "../lib/events"
import { mount } from "../test/mount"
import TabCapsulesController from "./tab_capsules_controller"

const badge = () => document.querySelector<HTMLElement>(".tab-bar__capsules")!
const number = () => badge().querySelector(".tab-bar__badge")?.textContent
const spoken = () => badge().querySelector(".visually-hidden")?.textContent

describe("the Capsule tab's badge on the server markup", () => {
  it("follows a change of the bank, both reserves added, and hides at zero", async () => {
    await mount(badgeHtml, { "tab-capsules": TabCapsulesController })
    expect(number()).toBe("1")

    dispatchGameble("gameble:bank-changed", { available: 7, special: 3 })
    expect(number()).toBe("10")
    expect(spoken()).toBe("10 capsules ready to open")
    expect(badge().hidden).toBe(false)

    dispatchGameble("gameble:bank-changed", { available: 0, special: 0 })
    expect(badge().hidden).toBe(true)
  })
})
