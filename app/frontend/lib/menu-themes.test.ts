import { describe, expect, it } from "vitest"
import tokensCss from "../styles/tokens.css?raw"
import {
  THEME_KEYS,
  THEME_SCHEMES,
  contrastFailures,
  degreesApart,
  menuThemesStylesheet,
  oklch,
  themeColours,
  themedTokens,
  tokenColours,
} from "../../../script/menu_themes/themes.mjs"

const A_DEGREE_LOST_TO_ROUNDING = 1.5
const DEGREES_THAT_LOOK_ALIKE = 25
const DEGREES_THAT_ARE_NEIGHBOURS = 40
const TINTS_APART = 0.6
const YELLOWS = { from: 85, to: 110 }
const ACCENT_FAMILY = ["--color-ground", "--color-panel", "--color-panel-raised", "--color-text", "--color-accent-hi"]
const LINES = ["--color-line", "--color-line-soft", "--color-line-deep"]
const BUTTON_FAMILY = ["--color-lime", "--color-gold", "--color-alert", "--color-live-red", "--color-danger-text"]

const tokens = tokenColours(tokensCss)
const keys = THEME_KEYS
const scheme = (key: string) => THEME_SCHEMES[key]
const colours = (key: string) => themeColours(scheme(key), tokens)
const hueOf = (colour: string) => oklch(colour).hue
const lightnessOf = (colour: string) => oklch(colour).lightness
const chromaOf = (colour: string) => oklch(colour).chroma
const ahead = (hue: number, of: number) => (hue - of + 360) % 360
const pairs = keys.flatMap((key, at) => keys.slice(at + 1).map((other) => [key, other]))
const apart = (part: "accent" | "button", key: string, other: string) =>
  degreesApart(scheme(key)[part], scheme(other)[part])
const yellow = (hue: number) => hue >= YELLOWS.from && hue <= YELLOWS.to

describe("the colours of a menu theme", () => {
  it("come from one scheme for each of the 43 theme sets, in the catalogue's order", () => {
    expect(keys).toHaveLength(43)
    expect(Object.keys(THEME_SCHEMES)).toEqual(keys)
  })

  it("give no two themes the same look: the accents or the buttons stand 25 degrees apart", () => {
    for (const [key, other] of pairs) {
      const furthest = Math.max(apart("accent", key, other), apart("button", key, other))

      expect(furthest, `${key} and ${other}`).toBeGreaterThanOrEqual(DEGREES_THAT_LOOK_ALIKE)
    }
  })

  it("tint differently the grounds of two themes whose accents and buttons are neighbours", () => {
    for (const [key, other] of pairs) {
      if (Math.max(apart("accent", key, other), apart("button", key, other)) >= DEGREES_THAT_ARE_NEIGHBOURS) continue

      expect(Math.abs(scheme(key).tint - scheme(other).tint), `${key} and ${other}`).toBeGreaterThanOrEqual(TINTS_APART)
    }
  })

  it("turn the accent's family as one piece: grounds, lines and texts stay around the accent as they do in the tokens", () => {
    for (const key of keys) {
      for (const token of [...ACCENT_FAMILY, ...LINES].filter((name) => chromaOf(colours(key)[name]) > 0.01)) {
        const fromTheAccent = ahead(hueOf(colours(key)[token]), scheme(key).accent)
        const inTheTokens = ahead(hueOf(tokens[token]), hueOf(tokens["--color-accent"]))

        expect(degreesApart(fromTheAccent, inTheTokens), `${key} ${token}`).toBeLessThan(12)
        expect(lightnessOf(colours(key)[token]), `${key} ${token}`).toBeCloseTo(lightnessOf(tokens[token]), 1)
      }
    }
  })

  it("gather the button's family around the button: success, gold, alert and danger keep their order and half their spread", () => {
    const signed = (hue: number, of: number) => ((hue - of + 540) % 360) - 180

    for (const key of keys) {
      for (const token of BUTTON_FAMILY) {
        const fromTheButton = signed(hueOf(colours(key)[token]), scheme(key).button)
        const inTheTokens = signed(hueOf(tokens[token]), hueOf(tokens["--color-primary"]))

        expect(Math.abs(fromTheButton - inTheTokens / 2), `${key} ${token}`).toBeLessThan(6)
      }
      expect(degreesApart(hueOf(colours(key)["--color-live-red"]), scheme(key).button), key).toBeLessThan(60)
    }
  })

  it("keep the button's family off the accent: no signal colour takes the accent's hue", () => {
    for (const key of keys) {
      const buttonAheadOfTheAccent = ahead(scheme(key).button, scheme(key).accent)

      expect(buttonAheadOfTheAccent, key).toBeGreaterThanOrEqual(125)
      expect(buttonAheadOfTheAccent, key).toBeLessThanOrEqual(335)
    }
  })

  it("count yellow accents and yellow buttons, lightened so that none turns mustard", () => {
    const yellowAccents = keys.filter((key) => yellow(scheme(key).accent))
    const yellowButtons = keys.filter((key) => yellow(scheme(key).button))

    expect(yellowAccents.length).toBeGreaterThanOrEqual(3)
    expect(yellowButtons.length).toBeGreaterThanOrEqual(5)
    for (const key of yellowAccents) expect(lightnessOf(colours(key)["--color-accent"]), key).toBeGreaterThan(0.86)
    for (const key of yellowButtons) expect(lightnessOf(colours(key)["--color-primary"]), key).toBeGreaterThan(0.8)
  })

  it("lighten no colour that is not near yellow, and no dark colour", () => {
    expect(lightnessOf(colours("fighting")["--color-accent"])).toBeCloseTo(lightnessOf(tokens["--color-accent"]), 2)
    expect(lightnessOf(colours("fighting")["--color-primary"])).toBeCloseTo(lightnessOf(tokens["--color-primary"]), 2)
    for (const key of keys) {
      expect(lightnessOf(colours(key)["--color-on-lime"]), key).toBeCloseTo(lightnessOf(tokens["--color-on-lime"]), 1)
    }
  })

  it("tint the grounds as much as the scheme says, and leave the lines a dim shade of the accent whatever the tint", () => {
    const original = chromaOf(tokens["--color-panel"])

    expect(scheme("horror").tint).toBeLessThan(0.5)
    expect(chromaOf(colours("horror")["--color-panel"])).toBeLessThan(original * 0.5)
    expect(scheme("fighting").tint).toBeGreaterThan(1.8)
    expect(chromaOf(colours("fighting")["--color-panel"])).toBeGreaterThan(original * 1.7)
    for (const key of keys) {
      expect(chromaOf(colours(key)["--color-line-deep"]), key).toBeGreaterThan(0.06)
      expect(chromaOf(colours(key)["--color-line"]), key).toBeGreaterThan(0.03)
    }
  })

  it("turn every colour of the interface with the theme, and leave the rarities and the goals alone", () => {
    const turned = Object.keys(colours("rpg"))

    expect(turned).toEqual(themedTokens(tokens))
    expect(turned).toEqual(
      expect.arrayContaining(["--color-lime", "--color-gold", "--color-alert", "--color-text", "--color-panel"]),
    )
    expect(turned.filter((token) => /rarity|iridescence|legendaire|goal/.test(token))).toEqual([])
    expect(turned).not.toContain("--color-text-max")
  })

  it("give the accent and the button the hues of the scheme", () => {
    for (const key of keys) {
      expect(degreesApart(hueOf(colours(key)["--color-accent"]), scheme(key).accent), key).toBeLessThan(
        A_DEGREE_LOST_TO_ROUNDING,
      )
      expect(degreesApart(hueOf(colours(key)["--color-primary"]), scheme(key).button), key).toBeLessThan(
        A_DEGREE_LOST_TO_ROUNDING,
      )
    }
  })

  it("make a vivid colour as vivid as its new hue allows, by at most a third more", () => {
    const vividness = (key: string, token: string) => chromaOf(colours(key)[token]) / chromaOf(tokens[token])

    expect(vividness("deckbuilder", "--color-accent")).toBeGreaterThan(1.1)
    for (const key of keys) {
      for (const token of ["--color-accent", "--color-primary", "--color-lime"]) {
        expect(vividness(key, token), `${key} ${token}`).toBeLessThan(1.32)
      }
    }
  })

  it("lighten the button for its hover shade", () => {
    for (const key of keys) {
      const [button, hover] = ["--color-primary", "--color-primary-hover"].map((token) =>
        lightnessOf(colours(key)[token]),
      )

      expect(hover - button, key).toBeGreaterThan(0.04)
    }
  })

  it("draw the Souls-like theme in ember orange on ash grounds, with bronze lines and a red button", () => {
    expect(colours("souls_like")).toMatchObject({
      "--color-accent": "#f59d5e",
      "--color-primary": "#fe485a",
      "--color-primary-hover": "#ff8285",
      "--color-lime": "#ff9ea0",
      "--color-panel": "#1c1915",
      "--color-line-deep": "#925926",
    })
  })

  it("pass the contrast floor for every theme", () => {
    expect(keys.flatMap((key) => contrastFailures(key, scheme(key), tokens))).toEqual([])
  })
})

describe("the menu themes' stylesheet", () => {
  const stylesheet = menuThemesStylesheet(keys, THEME_SCHEMES, tokensCss)
  const shared = stylesheet.slice(stylesheet.indexOf("[data-menu-theme] {"), stylesheet.indexOf('[data-menu-theme="'))
  const ruleOf = (key: string) => stylesheet.match(new RegExp(`\\[data-menu-theme="${key}"\\] \\{[^}]*\\}`))![0]

  it("has one rule per theme, on any element carrying the attribute, stating every colour the theme turns", () => {
    for (const key of keys) {
      for (const token of themedTokens(tokens)) {
        expect(ruleOf(key), `${key} ${token}`).toMatch(new RegExp(`${token}: #[0-9a-f]{3,6};`))
      }
    }
    expect(ruleOf("visual_novel")).toContain(`--color-accent: ${colours("visual_novel")["--color-accent"]};`)
  })

  it("restates the tokens built on a turned colour, before any theme's rule", () => {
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
    expect(shared).toContain("--color-chart-threshold: var(--color-alert);")
    expect(shared).not.toMatch(/#[0-9a-f]{3,6}/)
  })

  it("restores every original colour on the default theme, after every other rule", () => {
    const restored = ruleOf("default")

    for (const token of themedTokens(tokens)) expect(restored, token).toMatch(new RegExp(`${token}: #[0-9a-f]{3,6};`))
    expect(restored).toContain(`--color-accent: ${tokens["--color-accent"]};`)
    expect(restored).toContain(`--color-panel: ${tokens["--color-panel"]};`)
    expect(stylesheet.trimEnd().endsWith(restored)).toBe(true)
  })

  it("never states a rarity, an iridescence or a goal colour", () => {
    expect(stylesheet).not.toMatch(/--color-(rarity|iridescence|goal|plate-legendaire)[\w-]*:/)
  })

  it("refuses a theme set that has no scheme, naming it", () => {
    expect(() => menuThemesStylesheet(["souls_like", "a_new_set"], THEME_SCHEMES, tokensCss)).toThrow(
      "schemes.mjs has no scheme for a_new_set",
    )
  })

  it("refuses a theme under the floor, naming the theme and the pair", () => {
    const darkTextOnTheGrounds = tokensCss.replace(/--color-muted: #[0-9a-f]{6};/, "--color-muted: #4a5560;")

    expect(() => menuThemesStylesheet(["souls_like"], THEME_SCHEMES, darkTextOnTheGrounds)).toThrow(
      /souls_like: --color-muted #[0-9a-f]{6} on --color-panel-raised #[0-9a-f]{6} is \d\.\d\d:1, under 4\.5:1/,
    )
  })
})
