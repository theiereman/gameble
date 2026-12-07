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
  themedTokens,
  tokenColours,
} from "../../../script/menu_themes/themes.mjs"

const HARMONIES = [30, 60, 90, 120, 150, 180]
const A_DEGREE_LOST_TO_ROUNDING = 1.5
const DEGREES_THAT_LOOK_ALIKE = 25

const tokens = tokenColours(tokensCss)
const back = (key: string) => THEME_BACKS.find((candidate) => candidate.key === key)!
const allHues = themeHues(THEME_BACKS)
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
    expect(themeHues(THEME_BACKS.slice(0, 10))).toEqual(
      Object.fromEntries(keys.slice(0, 10).map((key) => [key, hues(key)])),
    )
  })

  it("turn every colour of the interface with the theme, at its own lightness, and leave the rarities and the goals alone", () => {
    const turned = Object.keys(colours("rpg"))

    expect(turned).toEqual(themedTokens(tokens))
    expect(turned).toEqual(
      expect.arrayContaining(["--color-lime", "--color-gold", "--color-alert", "--color-text", "--color-panel"]),
    )
    expect(turned.filter((token) => /rarity|iridescence|legendaire|goal/.test(token))).toEqual([])
    expect(turned).not.toContain("--color-text-max")
    for (const key of keys) {
      for (const token of turned.filter((name) => name !== "--color-primary-hover")) {
        expect(oklch(colours(key)[token]).lightness, `${key} ${token}`).toBeCloseTo(oklch(tokens[token]).lightness, 1)
      }
    }
  })

  it("give the accent and the button the hues of the scheme, the success green following the button", () => {
    for (const key of keys) {
      expect(degreesApart(hueOf(colours(key)["--color-accent"]), hues(key).accent), key).toBeLessThan(
        A_DEGREE_LOST_TO_ROUNDING,
      )
      expect(degreesApart(hueOf(colours(key)["--color-primary"]), hues(key).button), key).toBeLessThan(
        A_DEGREE_LOST_TO_ROUNDING,
      )
      expect(degreesApart(hueOf(colours(key)["--color-lime"]), hues(key).button), key).toBeLessThan(6)
    }
  })

  it("keep every other colour between the accent and the button, in the order the tokens have them", () => {
    for (const key of keys) {
      const [alert, gold] = ["--color-alert", "--color-gold"].map((token) => hueOf(colours(key)[token]))

      for (const hue of [alert, gold]) {
        expect(degreesApart(hue, hues(key).accent), key).toBeGreaterThan(20)
        expect(degreesApart(hue, hues(key).button), key).toBeGreaterThan(10)
      }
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

  it("draw the Souls-like theme in an orange accent and a turquoise button", () => {
    expect(colours("souls_like")).toMatchObject({
      "--color-accent": "#eea06e",
      "--color-primary": "#00ae8d",
      "--color-primary-hover": "#00caa5",
      "--color-lime": "#00dbb9",
    })
  })

  it("pass the contrast floor for every theme", () => {
    expect(keys.flatMap((key) => contrastFailures(key, hues(key), tokens))).toEqual([])
  })
})

describe("the menu themes' stylesheet", () => {
  const stylesheet = menuThemesStylesheet(THEME_BACKS, tokensCss)
  const shared = stylesheet.slice(stylesheet.indexOf("[data-menu-theme] {"), stylesheet.indexOf('[data-menu-theme="'))
  const ruleOf = (key: string) => stylesheet.match(new RegExp(`\\[data-menu-theme="${key}"\\] \\{[^}]*\\}`))![0]

  it("has one rule per theme, on any element carrying the attribute, stating where the theme turns the colour wheel", () => {
    for (const key of keys) {
      expect(ruleOf(key), key).toContain(`--menu-theme-accent-hue: ${Math.round(hues(key).accent * 10) / 10};`)
      expect(ruleOf(key), key).toContain(`--menu-theme-button-hue: ${Math.round(hues(key).button * 10) / 10};`)
    }
  })

  it("lets the browser turn the colours every hue can show, and restates the tokens built on a turned colour, before any theme's rule", () => {
    const panel = oklch(tokens["--color-panel"])

    expect(shared).toContain(
      `--color-panel: oklch(${(panel.lightness * 100).toFixed(2)}% ${panel.chroma.toFixed(4)} calc(`,
    )
    expect(shared).toContain("--color-accent: oklch(")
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
  })

  it("states in each theme's rule the colours too vivid for some hue, as the script fitted them", () => {
    expect(shared).not.toMatch(/--color-(primary|primary-hover|lime|gold|alert):/)
    for (const key of keys) {
      for (const token of [
        "--color-primary",
        "--color-primary-hover",
        "--color-lime",
        "--color-gold",
        "--color-alert",
      ]) {
        expect(ruleOf(key), `${key} ${token}`).toMatch(new RegExp(`${token}: #[0-9a-f]{3,6};`))
      }
    }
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

  it("refuses a theme under the floor, naming the theme and the pair", () => {
    const darkTextOnTheGrounds = tokensCss.replace(/--color-muted: #[0-9a-f]{6};/, "--color-muted: #4a5560;")

    expect(() => menuThemesStylesheet([back("souls_like")], darkTextOnTheGrounds)).toThrow(
      /souls_like: --color-muted #[0-9a-f]{6} on --color-panel-raised #[0-9a-f]{6} is \d\.\d\d:1, under 4\.5:1/,
    )
  })
})
