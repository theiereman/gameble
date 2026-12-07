import "./turbo"
import { onGameble } from "./events"

export const MENU_THEME_ATTRIBUTE = "data-menu-theme"

function pageTheme(): HTMLMetaElement | null {
  return document.head.querySelector<HTMLMetaElement>('meta[name="menu-theme"]')
}

function showMenuTheme(theme: string | null | undefined): void {
  if (theme) document.documentElement.setAttribute(MENU_THEME_ATTRIBUTE, theme)
  else document.documentElement.removeAttribute(MENU_THEME_ATTRIBUTE)
}

export function keepMenuThemeOnEveryPage(): void {
  onGameble("gameble:menu-theme-chosen", ({ theme }) => {
    showMenuTheme(theme)
    pageTheme()?.setAttribute("content", theme ?? "")
    window.Turbo.cache.clear()
  })
  // Turbo renders a page's head and body, never the attributes of the root element.
  document.addEventListener("turbo:render", () => showMenuTheme(pageTheme()?.content))
}
