// @vitest-environment happy-dom
import { describe, expect, it, vi } from "vitest"
import sheetHtml from "../../../test/frontend_fixtures/menu_theme_sheet.html?raw"
import { onGameble } from "../lib/events"
import { fakeFetch, type FakeRoute } from "../test/fake_fetch"
import { mount } from "../test/mount"
import MenuThemePickerController from "./menu_theme_picker_controller"

const tile = (key: string) => document.querySelector<HTMLElement>(`[data-key="${key}"]`)!
const radio = (key: string) => tile(key).querySelector<HTMLButtonElement>("[role=radio]")!
const note = (key: string) => tile(key).querySelector<HTMLElement>("[data-menu-theme-picker-target=note]")!
const status = () => document.querySelector("[role=status]")!.textContent
const checked = () =>
  [...document.querySelectorAll("[role=radio][aria-checked=true]")].map(
    (option) => option.closest<HTMLElement>("[data-key]")!.dataset.key,
  )
const settled = () => new Promise((resolve) => setTimeout(resolve, 30))

const answer = (body: object, httpStatus = 200): FakeRoute => ({
  status: httpStatus,
  headers: { "Content-Type": "application/json" },
  body: JSON.stringify(body),
})

async function mountSheet(route: FakeRoute = answer({ theme: null, announcement: "Menu theme removed." })) {
  const { calls } = fakeFetch({ "PATCH /en/personalization/theme": route })
  const chosen = vi.fn()
  const stopListening = onGameble("gameble:menu-theme-chosen", ({ theme }) => chosen(theme))
  await mount(sheetHtml, { "menu-theme-picker": MenuThemePickerController })
  return { calls, chosen, stopListening }
}

function press(key: string) {
  document.activeElement!.dispatchEvent(new KeyboardEvent("keydown", { key, bubbles: true, cancelable: true }))
}

describe("the menu theme picker on the server markup", () => {
  it("checks the chosen theme, says it, and tells the page which theme to wear", async () => {
    const { calls, chosen, stopListening } = await mountSheet()
    expect(checked()).toEqual(["rpg"])

    radio("default").click()
    await settled()

    expect(await calls[0].clone().json()).toEqual({ theme: "" })
    expect(checked()).toEqual(["default"])
    expect(chosen).toHaveBeenCalledExactlyOnceWith(null)
    expect(status()).toBe("Menu theme removed.")
    stopListening()
  })

  it("sends nothing for the theme already worn", async () => {
    const { calls, stopListening } = await mountSheet()
    radio("rpg").click()
    await settled()
    expect(calls).toHaveLength(0)
    stopListening()
  })

  it("states a locked theme's condition in its tile and sends nothing", async () => {
    const { calls, stopListening } = await mountSheet()
    expect(note("horror").hidden).toBe(true)

    radio("horror").click()
    await settled()

    expect(note("horror").hidden).toBe(false)
    expect(status()).toBe("Complete the Horror set at 100% to unlock this theme.")
    expect(checked()).toEqual(["rpg"])
    expect(calls).toHaveLength(0)
    stopListening()
  })

  it("moves the focus between themes with the arrows and Home, choosing none", async () => {
    const { calls, stopListening } = await mountSheet()
    const options = [...document.querySelectorAll<HTMLElement>("[role=radio]")]
    const horror = options.indexOf(radio("horror"))

    radio("horror").focus()
    press("ArrowRight")
    expect(document.activeElement).toBe(options[horror + 1])
    press("Home")
    expect(document.activeElement).toBe(radio("default"))
    expect(checked()).toEqual(["rpg"])
    expect(calls).toHaveLength(0)
    stopListening()
  })

  it.each([
    [
      "the server's words when it refuses",
      answer({ error: { message: "This menu theme is still locked." } }, 422),
      "This menu theme is still locked.",
    ],
    [
      "the network's loss",
      () => {
        throw new TypeError("offline")
      },
      "The menu theme could not be applied. Try again.",
    ],
  ])("says %s in the tile, the active theme kept", async (_, route, message) => {
    const { chosen, stopListening } = await mountSheet(route as FakeRoute)

    radio("default").click()
    await settled()

    expect(note("default")?.textContent?.trim()).toBe(message)
    expect(note("default").hidden).toBe(false)
    expect(status()).toBe(message)
    expect(checked()).toEqual(["rpg"])
    expect(chosen).not.toHaveBeenCalled()
    stopListening()
  })
})
