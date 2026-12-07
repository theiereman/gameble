import { describe, expect, it } from "vitest"
import tokensCss from "../styles/tokens.css?raw"
import {
  THEME_BACKS,
  contrastFailures,
  degreesApart,
  menuThemesStylesheet,
  oklch,
  themeColours,
  themeHues,
  tokenColours,
} from "../../../script/menu_themes/themes.mjs"

const HARMONIES = [120, 150, 180]
const A_DEGREE_LOST_TO_ROUNDING = 1.5
const INTERFACE_COLOURS = ["--color-alert", "--color-danger-text", "--color-lime"]

const tokens = tokenColours(tokensCss)
const back = (key: string) => THEME_BACKS.find((candidate) => candidate.key === key)!
const colours = (key: string) => themeColours(back(key), tokens)
const hues = (key: string) => themeHues(back(key), tokens)
const hueOf = (colour: string) => oklch(colour).hue
const keys = THEME_BACKS.map(({ key }) => key)

describe("the colours of a menu theme", () => {
  it("come from the 43 theme set backs", () => {
    expect(THEME_BACKS).toHaveLength(43)
  })

  it("set the button on a triad, a split complement or the complement of the accent", () => {
    for (const key of keys) {
      const apart = degreesApart(hues(key).accent, hues(key).button)

      expect(
        HARMONIES.some((harmony) => Math.abs(apart - harmony) < 0.001),
        `${key}: ${apart}`,
      ).toBe(true)
    }
  })

  it("give the accent the hue of the back's primary colour, and the button a triad of it by default", () => {
    expect(hues("roguelike").accent).toBeCloseTo(hueOf(back("roguelike").primary))
    expect(degreesApart(hues("roguelike").accent, hues("roguelike").button)).toBeCloseTo(120)
  })

  it("follow the back's other colour to the harmony it stands near", () => {
    expect(degreesApart(hues("rpg").accent, hues("rpg").button)).toBeCloseTo(150)
    expect(degreesApart(hues("rpg").button, hueOf(back("rpg").secondary))).toBeLessThan(30)
  })

  it("take the hue of the back's other colour where its primary is a grey", () => {
    expect(hues("city_builder").accent).toBeCloseTo(hueOf(back("city_builder").secondary))
    expect(hues("medieval").accent).toBeCloseTo(hueOf(back("medieval").secondary))
  })

  it("put the back's hue on the button where it resembles an alert, a danger or a success, and never give such an accent", () => {
    for (const key of ["souls_like", "horror", "farming"]) {
      expect(hues(key).button, key).toBeCloseTo(hueOf(back(key).primary))
    }
    for (const key of keys) {
      for (const token of INTERFACE_COLOURS) {
        expect(degreesApart(hues(key).accent, hueOf(tokens[token])), `${key} and ${token}`).toBeGreaterThanOrEqual(20)
      }
    }
  })

  it("keep the lightness of the original accent and button, whatever the hue", () => {
    for (const key of keys) {
      for (const token of ["--color-accent", "--color-accent-hi", "--color-accent-press", "--color-primary"]) {
        expect(oklch(colours(key)[token]).lightness, `${key} ${token}`).toBeCloseTo(oklch(tokens[token]).lightness, 1)
      }
      expect(Math.abs(hueOf(colours(key)["--color-accent"]) - hues(key).accent), key).toBeLessThan(
        A_DEGREE_LOST_TO_ROUNDING,
      )
    }
  })

  it("lighten the button for its hover shade", () => {
    for (const key of keys) {
      const [button, hover] = ["--color-primary", "--color-primary-hover"].map(
        (token) => oklch(colours(key)[token]).lightness,
      )

      expect(hover - button, key).toBeGreaterThan(0.05)
    }
  })

  it("draw the RPG theme in a violet accent and an amber button", () => {
    expect(colours("rpg")).toEqual({
      "--color-accent": "#c2a4f2",
      "--color-accent-hi": "#e2d2fe",
      "--color-accent-press": "#d4bcfd",
      "--color-primary": "#b49000",
      "--color-primary-hover": "#d1a900",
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

  it("refuses a theme under the floor, naming the theme and the pair", () => {
    const whiteOnTheButton = tokensCss.replace(/--color-on-lime: #[0-9a-f]{6};/, "--color-on-lime: #ffffff;")

    expect(() => menuThemesStylesheet([back("souls_like")], whiteOnTheButton)).toThrow(
      "souls_like: --color-on-lime #ffffff on --color-primary #e27103 is 3.18:1, under 4.5:1",
    )
  })
})
