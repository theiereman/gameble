import { describe, expect, it } from "vitest"
import tokens from "../styles/tokens.css?raw"

const THEMED_TOKENS = [
  "--color-accent",
  "--color-accent-hi",
  "--color-accent-press",
  "--color-on-accent",
  "--color-line",
  "--color-line-soft",
  "--color-line-deep",
  "--color-primary",
  "--color-primary-hover",
  "--color-backdrop",
  "--color-ground",
  "--color-steam-bar",
  "--color-panel",
  "--color-panel-sunken",
  "--color-panel-raised",
  "--color-input",
]

const OTHER_TOKENS_OF_A_THEMED_COLOUR = [
  "--color-chart-destroyed",
  "--color-crest-deep",
  "--color-crest-night",
  "--color-middling",
  "--color-rarity-rare",
  "--color-rarity-rare-lo",
]

const SHEETS_THAT_SET_THE_TOKENS = ["styles/tokens.css", "styles/menu-themes.css"]

const OTHER_USES_OF_A_THEMED_COLOUR: Record<string, Record<string, string[]>> = {
  "the standard capsule's blue and its ink": {
    "lib/booster_capsule_timeline.ts": ["#66c0f4"],
    "styles/booster-capsule.css": ["#1b2838", "#66c0f4"],
  },
  "particles and sparks": {
    "lib/booster_sparks.ts": ["#66c0f4"],
    "lib/duel_arena_palette.ts": ["#2a6f9a", "#66c0f4"],
  },
}

const sources: Record<string, string> = import.meta.glob(
  ["../styles/*.css", "./**/*.ts", "../controllers/**/*.ts", "!../**/*.test.ts"],
  { query: "?raw", import: "default", eager: true },
)

const fromFrontend = (path: string) => path.replace(/^\.\.\//, "").replace(/^\.\//, "lib/")

const hex = (channels: string[]) =>
  `#${channels.map((channel) => Number(channel).toString(16).padStart(2, "0")).join("")}`

const colourLiterals = (source: string) => [
  ...Array.from(source.matchAll(/#([0-9a-f]{6})(?:[0-9a-f]{2})?\b/gi), ([, rgb]) => `#${rgb.toLowerCase()}`),
  ...Array.from(source.matchAll(/rgba?\(\s*(\d+)[\s,]+(\d+)[\s,]+(\d+)/g), ([, ...channels]) => hex(channels)),
]

const NAMES_OF_A_GOOD_OUTCOME = /leading|leader\b|--won\b|"won"|"win"|"wins"|--hit\b|--up\b|__ours\b/
const COLOURS_A_THEME_DRAWS_LIKE_A_BAD_OUTCOME = /var\(--color-(?:lime|gold|attention)\)/

const rulesOf = (sheet: string) =>
  Array.from(sheet.replace(/\/\*[\s\S]*?\*\//g, "").matchAll(/([^{};]+)\{([^{}]*)\}/g), ([, selector, body]) => ({
    selector: selector.trim(),
    body,
  }))

const themedColours = THEMED_TOKENS.map((token) => tokens.match(new RegExp(`${token}: (#[0-9a-f]{6});`))?.[1])

const themedLiterals = (source: string) =>
  [...new Set(colourLiterals(source).filter((colour) => themedColours.includes(colour)))].sort()

describe("the colours a menu theme sets", () => {
  it("are each stated once in the tokens, apart from the tokens that share a colour by another meaning", () => {
    expect(themedColours).not.toContain(undefined)

    const holders = tokens
      .split("\n")
      .filter((line) => themedLiterals(line).length > 0)
      .map((line) => line.trim().split(":")[0])

    expect(holders.sort()).toEqual([...THEMED_TOKENS, ...OTHER_TOKENS_OF_A_THEMED_COLOUR].sort())
  })

  it("are written raw in no stylesheet or script outside the token sheets, apart from the uses named here", () => {
    const raw = Object.fromEntries(
      Object.entries(sources)
        .map(([path, source]): [string, string[]] => [fromFrontend(path), themedLiterals(source)])
        .filter(([path, colours]) => colours.length > 0 && !SHEETS_THAT_SET_THE_TOKENS.includes(path)),
    )

    expect(raw).toEqual(Object.assign({}, ...Object.values(OTHER_USES_OF_A_THEMED_COLOUR)))
  })

  it("draw no good outcome in a colour that some theme also gives to a bad one", () => {
    const misread = Object.entries(sources)
      .filter(([path]) => path.endsWith(".css"))
      .flatMap(([, sheet]) => rulesOf(sheet))
      .filter(({ selector }) => NAMES_OF_A_GOOD_OUTCOME.test(selector))
      .filter(({ body }) => COLOURS_A_THEME_DRAWS_LIKE_A_BAD_OUTCOME.test(body))
      .map(({ selector }) => selector)

    expect(misread).toEqual([])
  })
})
