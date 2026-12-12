import { describe, expect, it } from "vitest"
import suggestions from "../../../test/frontend_fixtures/trade_suggestions.html?raw"
import { DRAFT_PREFIX } from "../lib/trade_board_draft"
import { mount } from "../test/mount"
import TradeSuggestionsController from "./trade_suggestions_controller"

const draftKey = () => /data-draft-key="([^"]+)"/.exec(suggestions)![1]
const storeDraft = () =>
  window.localStorage.setItem(
    `${DRAFT_PREFIX}${draftKey()}`,
    JSON.stringify({ give: [{ key: "portal--s1", quantity: 1 }] }),
  )
const section = () => document.querySelector<HTMLElement>(".trade-suggestions")!
const row = () => document.querySelector<HTMLElement>(".trade-suggestion")!
const mountList = () => mount(suggestions, { "trade-suggestions": TradeSuggestionsController })

describe("the trade suggestions on the server markup", () => {
  it("lists a friend whose board is not stored", async () => {
    await mountList()

    expect(section().hidden).toBe(false)
    expect(row().hidden).toBe(false)
  })

  it("leaves out a friend whose board is stored as a draft, and the section once none is left", async () => {
    storeDraft()

    await mountList()

    expect(row().hidden).toBe(true)
    expect(section().hidden).toBe(true)
  })

  it("follows a draft stored by another tab", async () => {
    await mountList()
    storeDraft()

    window.dispatchEvent(new StorageEvent("storage", { key: `${DRAFT_PREFIX}${draftKey()}` }))

    expect(section().hidden).toBe(true)
  })
})
