// @vitest-environment happy-dom
import { describe, expect, it, vi } from "vitest"
import hubHtml from "../../../test/frontend_fixtures/hub.html?raw"
import { mount } from "../test/mount"
import HubMenuController from "./hub_menu_controller"

const menu = () => document.querySelector<HTMLElement>(".hub-menu")!
const extras = () => document.querySelector<HTMLElement>("#hub-menu-extras")!
const main = () => menu().querySelector<HTMLElement>(":scope > ol:not(#hub-menu-extras)")!
const item = (list: HTMLElement, key: string) => list.querySelector<HTMLElement>(`[aria-keyshortcuts="${key}"]`)!
const entry = () => item(main(), "8")
const back = () => item(extras(), "Escape")

// Which items a key or the pointer activated, no navigation following.
const activated: string[] = []
const activate = (event: Event) => {
  event.preventDefault()
  const href = (event.target as Element).closest("a")?.getAttribute("href")
  if (href) activated.push(href)
}

function press(target: HTMLElement, key: string) {
  target.focus()
  target.dispatchEvent(new KeyboardEvent("keydown", { key, bubbles: true, cancelable: true }))
}

async function mountHub(html: string = hubHtml) {
  activated.length = 0
  vi.spyOn(HTMLElement.prototype, "getClientRects").mockReturnValue([{}] as unknown as DOMRectList)
  await mount(html, { "hub-menu": HubMenuController })
  menu().addEventListener("click", activate)
}

describe("the hub's menu on the server markup", () => {
  it("opens the item whose number is pressed inside the menu, and none from outside it or disabled", async () => {
    await mountHub()
    for (const key of ["3", "4", "5"]) press(item(main(), "1"), key)
    expect(activated).toEqual(["/en/trades", "/en/market", "/en/duels"])

    press(item(main(), "1"), "0")
    press(document.body, "2")
    item(main(), "2").setAttribute("aria-disabled", "true")
    press(item(main(), "1"), "2")
    expect(activated).toHaveLength(3)
  })

  it("swaps the menu for the extras with 8, Escape or the back row bringing it back, the focus following", async () => {
    await mountHub()
    press(item(main(), "1"), "8")
    expect(extras().hidden).toBe(false)
    expect(main().hidden).toBe(true)
    expect(entry().getAttribute("aria-expanded")).toBe("true")
    expect(document.activeElement).toBe(back())

    press(back(), "Escape")
    expect(extras().hidden).toBe(true)
    expect(main().hidden).toBe(false)
    expect(entry().getAttribute("aria-expanded")).toBe("false")
    expect(document.activeElement).toBe(entry())

    entry().click()
    back().click()
    expect(extras().hidden).toBe(true)

    entry().click()
    press(back(), "1")
    expect(activated).toEqual(["/en/how-it-works"])
  })

  it("focuses the item last used once, in the extras it was in", async () => {
    await mountHub()
    entry().click()
    item(extras(), "1").click()

    await mountHub()
    expect(extras().hidden).toBe(false)
    expect(document.activeElement).toBe(item(extras(), "1"))

    await mountHub()
    expect(extras().hidden).toBe(true)
    expect(document.activeElement).toBe(document.body)
  })
})
