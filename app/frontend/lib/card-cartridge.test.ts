import { describe, expect, it } from "vitest"
import card from "../styles/card.css?raw"
import cartridge from "../styles/card-cartridge.css?raw"

const ruleBody = (stylesheet: string, selector: string) => {
  const at = stylesheet.indexOf(`${selector} {`)
  if (at < 0) throw new Error(`${selector} has no rule`)
  return stylesheet.slice(stylesheet.indexOf("{", at) + 1, stylesheet.indexOf("}", at))
}

const SIZES = [
  { size: "s", width: 112, height: 168, units: 56, band: 22 },
  { size: "m", width: 160, height: 240, units: 80, band: 40 },
  { size: "l", width: 208, height: 312, units: 80, band: 50 },
  { size: "xl", width: 240, height: 360, units: 80, band: 60 },
]

describe("the cartridge frame", () => {
  it.each(SIZES)("holds the $size card's art and leaves its title band", ({ size, width, height, units, band }) => {
    const rules = [
      ruleBody(cartridge, `.card--cartridge.card--${size}`),
      ruleBody(cartridge, ".card--cartridge"),
      ruleBody(card, `.card--${size}`),
    ]
    const px = (property: string) => {
      const value = rules.map((rule) => rule.match(new RegExp(`${property}:\\s*([\\d.]+)px;`))?.[1]).find(Boolean)
      if (!value) throw new Error(`${property} is not set in px`)
      return Number(value)
    }
    expect(px("--card-unit") * units).toBeCloseTo(width)

    const padding = 2 * px("--card-padding")
    expect(px("--card-art-width")).toBe(width - px("--card-frame-left") - px("--card-frame-right") - padding)

    const lines = px("--card-line-height") + px("--card-rarity-line-height") + 3 * px("--card-gap")
    const inside = height - px("--card-frame-top") - px("--card-frame-bottom") - padding
    expect(inside - lines - px("--card-art-height")).toBeGreaterThanOrEqual(band)
  })

  it("never flattens the tilting root", () => {
    expect(ruleBody(cartridge, ".card--cartridge")).not.toMatch(
      /^\s*(overflow|filter|opacity|clip-path|mask|mix-blend-mode|isolation):/m,
    )
  })
})
