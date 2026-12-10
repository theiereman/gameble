// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from "vitest"
import heldHtml from "../../../test/frontend_fixtures/booster_held.html?raw"
import { heldFromHtml } from "../lib/booster_held_markup"
import { QUEUE_STORAGE_KEY } from "../lib/opening_queue"
import { cleanBoosterScreen, mountBooster, settle } from "../test/booster_screen"

const valve = {
  kind: "developer",
  key: "valve",
  name: "Valve",
  tier: "bronze",
  required: 3,
  held: 3,
  total: 20,
  thresholds: [{ tier: "bronze", required: 3 }],
  url: "/en/library/sets/developer/valve",
}

const confirmation = {
  headers: { "Content-Type": "application/json" },
  body: JSON.stringify({
    ...heldFromHtml(heldHtml),
    bank: { available: 0, special: 0, openable: 0, reserveFull: false, nextSpecialKind: null },
    serverTime: new Date().toISOString(),
    setTiers: [valve],
    goalsReached: [],
    next: null,
  }),
}

// The player left the page while the capsule it holds was still waiting for its confirmation.
function leftUnconfirmed(search: string) {
  localStorage.setItem(QUEUE_STORAGE_KEY, JSON.stringify([{ token: "TOKEN", key: "key-1", reserve: "standard" }]))
  history.replaceState(null, "", `/en/booster${search}`)
}

const cut = () => {
  throw new TypeError("Failed to fetch")
}

const revealedCards = () => document.querySelectorAll(".booster-card[data-revealed]")
const banner = () => document.querySelector(".booster-celebration__banner")

describe("coming back to the booster page with a capsule still to confirm", () => {
  afterEach(() => {
    cleanBoosterScreen()
    localStorage.clear()
    history.replaceState(null, "", "/")
  })

  it("brings back the hand the address names, and celebrates once its confirmation lands", async () => {
    leftUnconfirmed("?pack=TOKEN")
    let online = false
    await mountBooster({ "POST /en/packs": () => (online ? confirmation : cut()) })
    await settle(10)

    expect(revealedCards()).toHaveLength(5)
    expect(banner()).toBeNull()

    online = true
    window.dispatchEvent(new Event("online"))
    await settle(10)

    expect(revealedCards()).toHaveLength(5)
    expect(banner()).not.toBeNull()
  })

  it("celebrates a set reached by a confirmation whose hand is not on the screen", async () => {
    leftUnconfirmed("")
    await mountBooster({ "POST /en/packs": confirmation })
    await settle(10)

    expect(revealedCards()).toHaveLength(0)
    expect(banner()).not.toBeNull()
  })
})
