// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import heldHtml from "../../../test/frontend_fixtures/booster_held.html?raw"
import pageHtml from "../../../test/frontend_fixtures/booster_page.html?raw"
import { heldFromHtml, heldOfTemplates } from "./booster_held_markup"
import { serverTemplate } from "./server_html"

describe("a held capsule read from its server template", () => {
  it("carries the pack, the equipped back, the counts now and every card with its three faces", () => {
    const held = heldFromHtml(heldHtml)!

    expect(held.pack).toEqual({
      token: "TOKEN",
      kind: "regular",
      url: "/en/packs/TOKEN",
      revealUrl: "/en/packs/TOKEN/reveal",
      cardBack: {
        key: "set-theme-rpg",
        urls: {
          s: "/assets/back-theme-rpg-s.png",
          m: "/assets/back-theme-rpg-m.png",
          xl: "/assets/back-theme-rpg-xl.png",
        },
      },
    })
    expect(held.tierCountsBefore).toEqual({ common: 0, uncommon: 0, rare: 0, epic: 1, legendary: 0 })
    expect(held.cards.map((card) => card.slug)).toEqual(["tin-soldier", "portal", "tin-soldier", "portal", "portal"])
    expect(held.cards.map((card) => card.firstCopy)).toEqual([true, false, false, false, false])
    expect(held.cards[0]).toMatchObject({ season: 1, tier: "common", title: "Tin Soldier", year: 2024, goals: "" })
    for (const card of held.cards) {
      for (const size of ["s", "m", "xl"] as const) {
        const face = serverTemplate(card.faces[size]).content.firstElementChild
        expect(face?.classList.contains(`card--${size}`)).toBe(true)
      }
    }
  })

  it("is none from markup that is no capsule, or a capsule without a token or cards", () => {
    expect(heldFromHtml("<p>no</p>")).toBeNull()
    expect(heldFromHtml('<template data-token="abc"></template>')).toBeNull()
    expect(heldFromHtml(heldHtml.replace('data-token="TOKEN"', 'data-token=""'))).toBeNull()
  })
})

describe("the capsules a booster page holds", () => {
  it("are read by reserve from the page's held templates", () => {
    const templates = Array.from(
      serverTemplate(pageHtml).content.querySelectorAll<HTMLTemplateElement>("template[data-booster-target=held]"),
    )
    const held = heldOfTemplates(templates)

    expect(held.standard?.cards).toHaveLength(5)
    expect(held.special?.cards).toHaveLength(3)
    expect(heldOfTemplates([])).toEqual({ standard: null, special: null })
  })
})
