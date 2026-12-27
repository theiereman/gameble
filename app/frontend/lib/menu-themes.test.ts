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
const SIGNALS = ["--color-lime", "--color-gold", "--color-attention", "--color-reserve-full", "--color-live-red-hi"]
const GOOD_SIDE = ["--color-gain", "--color-gain-gold"]
const BAD_SIDE = ["--color-alert", "--color-loss", "--color-danger-text"]
const RED = 0
const CONTRAST_BETWEEN_THE_TWO_HUES = 90
const COLOURED = 0.04

const tokens = tokenColours(tokensCss)
const keys = THEME_KEYS
const scheme = (key: string) => THEME_SCHEMES[key]
const colours = (key: string) => themeColours(scheme(key), tokens)
const hueOf = (colour: string) => oklch(colour).hue
const lightnessOf = (colour: string) => oklch(colour).lightness
const chromaOf = (colour: string) => oklch(colour).chroma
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

  it("show two hues and no third: every coloured token has exactly the accent's hue or the button's", () => {
    for (const key of keys) {
      for (const [token, colour] of Object.entries(colours(key)).filter(([, value]) => chromaOf(value) > COLOURED)) {
        const fromEither = Math.min(
          degreesApart(hueOf(colour), scheme(key).accent),
          degreesApart(hueOf(colour), scheme(key).button),
        )

        expect(fromEither, `${key} ${token} ${colour}`).toBeLessThan(6)
      }
    }
  })

  it("give the accent's hue to the grounds, the lines and the texts, at their own lightness", () => {
    for (const key of keys.filter((candidate) => scheme(candidate).tint >= 1)) {
      for (const token of ["--color-panel-raised", "--color-line", "--color-line-soft", "--color-line-deep"]) {
        expect(degreesApart(hueOf(colours(key)[token]), scheme(key).accent), `${key} ${token}`).toBeLessThan(8)
        expect(lightnessOf(colours(key)[token]), `${key} ${token}`).toBeCloseTo(lightnessOf(tokens[token]), 1)
      }
    }
  })

  it("draw every light signal in one colour: success, gold and attention are the same", () => {
    for (const key of keys) {
      const signal = colours(key)["--color-lime"]

      for (const token of SIGNALS) expect(colours(key)[token], `${key} ${token}`).toBe(signal)
      expect(degreesApart(hueOf(signal), scheme(key).button), key).toBeLessThan(4)
      expect(colours(key)["--color-primary"], key).not.toBe(signal)
    }
  })

  it("give two opposite meanings one hue each, the bad side the one nearer to red", () => {
    for (const key of keys) {
      const [good] = GOOD_SIDE.map((token) => colours(key)[token])
      const [bad] = BAD_SIDE.map((token) => colours(key)[token])

      for (const token of GOOD_SIDE) expect(colours(key)[token], `${key} ${token}`).toBe(good)
      for (const token of BAD_SIDE) expect(colours(key)[token], `${key} ${token}`).toBe(bad)
      expect([good, bad].sort(), key).toEqual([colours(key)["--color-accent"], colours(key)["--color-lime"]].sort())
      expect(degreesApart(hueOf(bad), RED), key).toBeLessThan(degreesApart(hueOf(good), RED))
      expect(degreesApart(hueOf(colours(key)["--color-danger-bg"]), hueOf(bad)), key).toBeLessThan(6)
      expect(degreesApart(hueOf(colours(key)["--color-gain-gold-deep"]), hueOf(good)), key).toBeLessThan(6)
    }
  })

  it("tell apart the steps of a scale: the bronze, silver and gold tiers, a weak, a middling and a strong stat", () => {
    for (const key of keys) {
      const tiers = ["--color-tier-bronze", "--color-tier-silver", "--color-gold"].map((token) => colours(key)[token])
      const stats = ["--color-alert", "--color-middling", "--color-gain"].map((token) => colours(key)[token])

      expect(new Set(tiers).size, key).toBe(3)
      expect(new Set(stats).size, key).toBe(3)
      expect([colours(key)["--color-accent"], ...stats], key).not.toContain(colours(key)["--color-preview"])
    }
  })

  it("set the two hues of a theme really apart", () => {
    for (const key of keys) {
      expect(degreesApart(scheme(key).accent, scheme(key).button), key).toBeGreaterThanOrEqual(
        CONTRAST_BETWEEN_THE_TWO_HUES,
      )
    }
  })

  it("count yellow accents and yellow buttons, lightened so that none turns mustard", () => {
    const yellowAccents = keys.filter((key) => yellow(scheme(key).accent))
    const yellowButtons = keys.filter((key) => yellow(scheme(key).button))

    expect(yellowAccents.length).toBeGreaterThanOrEqual(1)
    expect(yellowButtons.length).toBeGreaterThanOrEqual(4)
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
    const tinted = (key: string) => chromaOf(colours(key)["--color-panel"]) / original

    expect(tinted("souls_like")).toBeLessThan(0.5)
    expect(scheme("fighting").tint).toBeGreaterThan(1.8)
    expect(tinted("fighting")).toBeGreaterThan(1.6)
    for (const key of keys) {
      expect(chromaOf(colours(key)["--color-line-deep"]), key).toBeGreaterThan(0.06)
      expect(chromaOf(colours(key)["--color-line"]), key).toBeGreaterThan(0.03)
    }
  })

  it("turn every colour of the interface with the theme, and leave the rarities, the goals and the crests alone", () => {
    const turned = Object.keys(colours("rpg"))

    expect(turned).toEqual(themedTokens(tokens))
    expect(turned).toEqual(
      expect.arrayContaining(["--color-lime", "--color-gold", "--color-alert", "--color-text", "--color-panel"]),
    )
    expect(turned.filter((token) => /rarity|family|iridescence|legendaire|goal|crest/.test(token))).toEqual([])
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

    expect(Math.max(...keys.map((key) => vividness(key, "--color-accent")))).toBeGreaterThan(1.2)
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

  it("draw the Souls-like theme in ember orange on ash grounds, with rust lines and a turquoise button", () => {
    expect(colours("souls_like")).toMatchObject({
      "--color-accent": "#f59b74",
      "--color-primary": "#0daba4",
      "--color-primary-hover": "#3ec4bd",
      "--color-lime": "#0ad8d0",
      "--color-panel": "#1d1816",
      "--color-line-deep": "#a14d26",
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
    expect(shared).toContain("--color-chart-threshold: var(--color-attention);")
    expect(shared).not.toMatch(/#[0-9a-f]{3,6}/)
  })

  it("restores every original colour on the default theme, after every other rule", () => {
    const restored = ruleOf("default")

    for (const token of themedTokens(tokens)) expect(restored, token).toMatch(new RegExp(`${token}: #[0-9a-f]{3,6};`))
    expect(restored).toContain(`--color-accent: ${tokens["--color-accent"]};`)
    expect(restored).toContain(`--color-panel: ${tokens["--color-panel"]};`)
    expect(stylesheet.trimEnd().endsWith(restored)).toBe(true)
  })

  it("never states a rarity, a family, an iridescence, a goal or a crest colour", () => {
    expect(stylesheet).not.toMatch(/--color-(rarity|family|iridescence|goal|crest|plate-legendaire)[\w-]*:/)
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
