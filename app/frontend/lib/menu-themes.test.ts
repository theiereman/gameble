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

const HARMONIES = [30, 60, 90, 120, 150, 180]
const A_DEGREE_LOST_TO_ROUNDING = 1.5
const DEGREES_THAT_LOOK_ALIKE = 25
const INTERFACE_COLOURS = ["--color-alert", "--color-danger-text", "--color-lime"]

const tokens = tokenColours(tokensCss)
const back = (key: string) => THEME_BACKS.find((candidate) => candidate.key === key)!
const allHues = themeHues(THEME_BACKS, tokens)
const hues = (key: string) => allHues[key]
const colours = (key: string) => themeColours(hues(key), tokens)
const hueOf = (colour: string) => oklch(colour).hue
const keys = THEME_BACKS.map(({ key }) => key)

describe("the colours of a menu theme", () => {
  it("come from the 43 theme set backs", () => {
    expect(THEME_BACKS).toHaveLength(43)
    expect(Object.keys(allHues)).toEqual(keys)
  })

  it("set the accent and the button on a harmony of each other", () => {
    for (const key of keys) {
      const apart = degreesApart(hues(key).accent, hues(key).button)

      expect(
        HARMONIES.some((harmony) => Math.abs(apart - harmony) < 0.001),
        `${key}: ${apart}`,
      ).toBe(true)
    }
  })

  it("give one of the two the hue of a colour of the back", () => {
    for (const key of keys) {
      const ofTheBack = [back(key).primary, back(key).secondary].map(hueOf)
      const worn = [hues(key).accent, hues(key).button]

      expect(
        worn.some((hue) => ofTheBack.some((backHue) => degreesApart(hue, backHue) < 0.001)),
        key,
      ).toBe(true)
    }
  })

  it("give the accent the hue of the back's primary colour, and the button a triad of it, to the first theme of a back", () => {
    expect(hues("roguelike").accent).toBeCloseTo(hueOf(back("roguelike").primary))
    expect(degreesApart(hues("roguelike").accent, hues("roguelike").button)).toBeCloseTo(120)
  })

  it("follow the back's other colour to the harmony it stands nearest", () => {
    expect(degreesApart(hues("cyberpunk").accent, hues("cyberpunk").button)).toBeCloseTo(180)
    expect(degreesApart(hues("cyberpunk").button, hueOf(back("cyberpunk").secondary))).toBeLessThan(30)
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

  it("give no button a yellow, which turns mustard at the button's lightness", () => {
    for (const key of keys) {
      expect(hues(key).button <= 75 || hues(key).button >= 119, `${key}: ${hues(key).button}`).toBe(true)
    }
  })

  it("give no two themes the same look, even those whose backs share both colours", () => {
    expect(back("souls_like")).toMatchObject({ primary: back("fps").primary, secondary: back("fps").secondary })
    for (const key of keys) {
      for (const other of keys.slice(keys.indexOf(key) + 1)) {
        const apart = [
          degreesApart(hues(key).accent, hues(other).accent),
          degreesApart(hues(key).button, hues(other).button),
        ]

        expect(Math.max(...apart), `${key} and ${other}`).toBeGreaterThanOrEqual(DEGREES_THAT_LOOK_ALIKE)
      }
    }
  })

  it("leave the earlier themes as they are when a theme is added after them", () => {
    expect(themeHues(THEME_BACKS.slice(0, 10), tokens)).toEqual(
      Object.fromEntries(keys.slice(0, 10).map((key) => [key, hues(key)])),
    )
  })

  it("keep the lightness of the original accent and button, whatever the hue", () => {
    for (const key of keys) {
      for (const token of ["--color-accent", "--color-accent-hi", "--color-accent-press", "--color-primary"]) {
        expect(oklch(colours(key)[token]).lightness, `${key} ${token}`).toBeCloseTo(oklch(tokens[token]).lightness, 1)
      }
      expect(degreesApart(hueOf(colours(key)["--color-accent"]), hues(key).accent), key).toBeLessThan(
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

  it("draw the Souls-like theme in a turquoise accent and an orange button", () => {
    expect(colours("souls_like")).toMatchObject({
      "--color-accent": "#5acdae",
      "--color-primary": "#e27103",
      "--color-primary-hover": "#fe8b33",
    })
  })

  it("pass the contrast floor for every theme", () => {
    expect(keys.flatMap((key) => contrastFailures(key, hues(key), tokens))).toEqual([])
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
    expect(shared.indexOf("--color-ground:")).toBeLessThan(shared.indexOf("--color-line:"))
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
      "--color-backdrop",
      "--color-ground",
      "--color-steam-bar",
      "--color-panel",
      "--color-panel-sunken",
      "--color-panel-raised",
      "--color-input",
    ]) {
      expect(restored).toContain(`${token}: ${tokens[token]};`)
    }
    expect(stylesheet.indexOf('[data-menu-theme="default"] {')).toBeGreaterThan(
      stylesheet.indexOf("[data-menu-theme] {"),
    )
  })

  it("gives the grounds and the panels the accent's hue, at the lightness and the vividness they have in the tokens", () => {
    const shared = stylesheet.slice(stylesheet.indexOf("[data-menu-theme] {"), stylesheet.indexOf('[data-menu-theme="'))
    const panel = oklch(tokens["--color-panel"])

    expect(shared).toContain(
      `--color-panel: oklch(${(panel.lightness * 100).toFixed(2)}% ${panel.chroma.toFixed(4)} var(--menu-theme-hue));`,
    )
    for (const key of keys) {
      expect(stylesheet, key).toContain(`--menu-theme-hue: ${Math.round(hues(key).accent)};\n}\n\n[data-menu-theme="`)
    }
  })

  it("never changes the text colours of an accent fill and of the button", () => {
    expect(stylesheet).not.toMatch(/--color-(on-accent|on-lime|text|text-bright|muted):/)
  })

  it("refuses a theme under the floor, naming the theme and the pair", () => {
    const whiteOnTheButton = tokensCss.replace(/--color-on-lime: #[0-9a-f]{6};/, "--color-on-lime: #ffffff;")

    expect(() => menuThemesStylesheet([back("souls_like")], whiteOnTheButton)).toThrow(
      "souls_like: --color-on-lime #ffffff on --color-primary #e27103 is 3.18:1, under 4.5:1",
    )
  })
})
