// @vitest-environment happy-dom
import { beforeAll, beforeEach, describe, expect, it, vi } from "vitest"
import { dispatchGameble } from "./events"
import { keepMenuThemeOnEveryPage, MENU_THEME_ATTRIBUTE } from "./menu_theme"

const clearSnapshots = vi.fn()

function rootTheme(): string | null {
  return document.documentElement.getAttribute(MENU_THEME_ATTRIBUTE)
}

function pageNames(theme: string): void {
  const meta = document.createElement("meta")
  meta.name = "menu-theme"
  meta.content = theme
  document.head.replaceChildren(meta)
}

function pageTheme(): string | null | undefined {
  return document.head.querySelector('meta[name="menu-theme"]')?.getAttribute("content")
}

function turboRenders(): void {
  document.dispatchEvent(new CustomEvent("turbo:render"))
}

beforeAll(() => {
  ;(window as unknown as { Turbo: unknown }).Turbo = { cache: { clear: clearSnapshots } }
  keepMenuThemeOnEveryPage()
})

beforeEach(() => {
  clearSnapshots.mockClear()
  document.documentElement.removeAttribute(MENU_THEME_ATTRIBUTE)
  pageNames("")
})

describe("the active menu theme on the root element", () => {
  it("is set when a theme is chosen, on the page too, and no snapshot of the old theme is kept", () => {
    dispatchGameble("gameble:menu-theme-chosen", { theme: "rpg" })

    expect(rootTheme()).toBe("rpg")
    expect(pageTheme()).toBe("rpg")
    expect(clearSnapshots).toHaveBeenCalledOnce()
  })

  it("is removed when the default theme is chosen", () => {
    dispatchGameble("gameble:menu-theme-chosen", { theme: "rpg" })

    dispatchGameble("gameble:menu-theme-chosen", { theme: null })

    expect(rootTheme()).toBeNull()
    expect(pageTheme()).toBe("")
  })

  it("follows the theme named by each page Turbo renders", () => {
    pageNames("horror")
    turboRenders()
    expect(rootTheme()).toBe("horror")

    pageNames("")
    turboRenders()
    expect(rootTheme()).toBeNull()
  })

  it("stays on the pages rendered after the choice, which name the chosen theme", () => {
    dispatchGameble("gameble:menu-theme-chosen", { theme: "rpg" })

    turboRenders()

    expect(rootTheme()).toBe("rpg")
  })

  it("is removed by a rendered page that names no theme at all", () => {
    dispatchGameble("gameble:menu-theme-chosen", { theme: "rpg" })
    document.head.replaceChildren()

    turboRenders()

    expect(rootTheme()).toBeNull()
  })
})
