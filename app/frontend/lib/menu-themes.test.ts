import { describe, expect, it } from "vitest"
import tokensCss from "../styles/tokens.css?raw"
import {
  THEME_BACKS,
  contrastFailures,
  menuThemesStylesheet,
  themeColours,
  tokenColours,
} from "../../../script/menu_themes/themes.mjs"

const DARK_BLUE_THEMES = ["metroidvania", "pirates", "strategy"]
const RED_THEMES = ["horror", "racing", "fighting", "hack_and_slash"]
const THEMES_OF_THE_ORIGINAL_ACCENT_BLUE = ["deckbuilder", "simulation", "open_world", "vr"]
const THEMES_OF_THE_BUTTON_GREENS = ["farming", "walking_simulator", "zombies"]
const GREY_AND_SILVER_THEMES = ["city_builder", "war", "medieval", "idle"]
const THEMES_WHOSE_ACCENT_IS_THE_SECONDARY = [
  ...DARK_BLUE_THEMES,
  ...RED_THEMES,
  ...THEMES_OF_THE_ORIGINAL_ACCENT_BLUE,
  ...THEMES_OF_THE_BUTTON_GREENS,
  ...GREY_AND_SILVER_THEMES,
]

const tokens = tokenColours(tokensCss)
const back = (key: string) => THEME_BACKS.find((candidate) => candidate.key === key)!
const colours = (key: string) => themeColours(back(key), tokens)
const keysWhere = (holds: (key: string) => boolean) => THEME_BACKS.map(({ key }) => key).filter(holds)

describe("the colours of a menu theme", () => {
  it("come from the 43 theme set backs", () => {
    expect(THEME_BACKS).toHaveLength(43)
    expect(THEMES_WHOSE_ACCENT_IS_THE_SECONDARY).toHaveLength(18)
  })

  it("take the back's secondary colour as accent for the 18 themes whose primary cannot be one", () => {
    const withSecondaryAccent = keysWhere((key) => colours(key)["--color-accent"] === back(key).secondary)

    expect(withSecondaryAccent.sort()).toEqual([...THEMES_WHOSE_ACCENT_IS_THE_SECONDARY].sort())
  })

  it("take the back's primary colour as accent and its secondary as button for the other 25", () => {
    const others = keysWhere((key) => !THEMES_WHOSE_ACCENT_IS_THE_SECONDARY.includes(key))

    expect(others).toHaveLength(25)
    for (const key of others) {
      expect(colours(key), key).toMatchObject({
        "--color-accent": back(key).primary,
        "--color-primary": back(key).secondary,
      })
    }
  })

  it("give the dark blue and the red themes a lighter shade of their primary as button", () => {
    for (const key of DARK_BLUE_THEMES) expect(colours(key)["--color-primary"], key).toBe("#4096cb")
    for (const key of RED_THEMES) expect(colours(key)["--color-primary"], key).toBe("#df6964")
  })

  it("keep the original green button and its hover shade on the grey and silver themes", () => {
    for (const key of GREY_AND_SILVER_THEMES) {
      expect(colours(key), key).toMatchObject({
        "--color-primary": tokens["--color-primary"],
        "--color-primary-hover": tokens["--color-primary-hover"],
      })
    }
  })

  it("give the button the back's primary where the accent took the secondary for another reason", () => {
    for (const key of [...THEMES_OF_THE_ORIGINAL_ACCENT_BLUE, ...THEMES_OF_THE_BUTTON_GREENS]) {
      expect(colours(key)["--color-primary"], key).toBe(back(key).primary)
    }
  })

  it("lighten the accent for its hover and pressed shades, and the button for its hover shade", () => {
    expect(colours("rpg")).toEqual({
      "--color-accent": "#b47cff",
      "--color-accent-hi": "#dbc0ff",
      "--color-accent-press": "#c89fff",
      "--color-primary": "#fff3c4",
      "--color-primary-hover": "#fff9e3",
    })
  })

  it("pass the contrast floor for every theme", () => {
    expect(THEME_BACKS.flatMap((themeBack) => contrastFailures(themeBack, tokens))).toEqual([])
  })
})

describe("the menu themes' stylesheet", () => {
  const stylesheet = menuThemesStylesheet(THEME_BACKS, tokensCss)

  it("has one rule per theme, on any element carrying the attribute", () => {
    for (const { key } of THEME_BACKS) expect(stylesheet).toContain(`\n[data-menu-theme="${key}"] {`)
  })

  it("derives the lines from the accent and restates the tokens built on them, before any theme's rule", () => {
    const shared = stylesheet.slice(stylesheet.indexOf("[data-menu-theme] {"), stylesheet.indexOf('[data-menu-theme="'))

    expect(shared).toContain("--color-line: color-mix(in srgb, var(--color-accent) 32%, var(--color-ground));")
    for (const token of [
      "--top-bar-rule",
      "--ticker-rule",
      "--panel-border",
      "--panel-soft-border",
      "--control-border",
    ]) {
      expect(shared).toContain(tokensCss.match(new RegExp(`${token}: .*;`))![0])
    }
    expect(shared).toContain(tokensCss.match(/--release-note-scanline: .*;/)![0])
  })

  it("restores every original colour on the default theme, after the rule that derives the lines", () => {
    const restored = stylesheet.slice(stylesheet.indexOf('[data-menu-theme="default"] {'))

    for (const token of [
      "--color-accent",
      "--color-accent-hi",
      "--color-accent-press",
      "--color-primary",
      "--color-primary-hover",
      "--color-line",
      "--color-line-soft",
      "--color-line-deep",
    ]) {
      expect(restored).toContain(`${token}: ${tokens[token]};`)
    }
    expect(stylesheet.indexOf('[data-menu-theme="default"] {')).toBeGreaterThan(
      stylesheet.indexOf("[data-menu-theme] {"),
    )
  })

  it("never changes the text colours of an accent fill and of the button", () => {
    expect(stylesheet).not.toMatch(/--color-on-(accent|lime):/)
  })

  it("refuses a back whose accent is under the floor, naming the theme and the pair", () => {
    const tooDark = { ...back("souls_like"), primary: "#3a2a1a" }

    expect(() => menuThemesStylesheet([tooDark], tokensCss)).toThrow(
      "souls_like: --color-accent #3a2a1a on --color-backdrop #05070a is 1.47:1, under 4.5:1",
    )
  })

  it("refuses a back whose button is too dark for its text", () => {
    const tooDark = { ...back("souls_like"), secondary: "#3a2a1a" }

    expect(() => menuThemesStylesheet([tooDark], tokensCss)).toThrow(
      "souls_like: --color-on-lime #0f1a03 on --color-primary #3a2a1a is 1.30:1, under 4.5:1",
    )
  })
})
