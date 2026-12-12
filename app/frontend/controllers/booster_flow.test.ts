// @vitest-environment happy-dom
import { afterEach, describe, expect, it, vi } from "vitest"
import heldHtml from "../../../test/frontend_fixtures/booster_held.html?raw"
import uncommonsHtml from "../../../test/frontend_fixtures/booster_held_uncommons.html?raw"
import pageHtml from "../../../test/frontend_fixtures/booster_page.html?raw"
import waitingHtml from "../../../test/frontend_fixtures/booster_page_waiting.html?raw"
import { heldFromHtml } from "../lib/booster_held_markup"
import { onGameble } from "../lib/events"
import { serverTemplate, templateMarkup } from "../lib/server_html"
import {
  activateCanister,
  card,
  cleanBoosterScreen,
  jsonRefusal,
  mountBooster,
  openBooster,
  reveal,
  settle,
} from "../test/booster_screen"

const announcements = () =>
  [...document.querySelectorAll("[data-booster-target=live] > span")].map((span) => span.textContent)
const open = () => document.querySelector<HTMLButtonElement>(".booster__open")!
const revealAll = () => document.querySelector<HTMLButtonElement>("[data-booster-actions-target=revealAll]")!
const status = () => document.querySelector("#booster")?.getAttribute("data-status")
const reason = () => document.querySelector<HTMLElement>(".booster__reason")!
const openingRequests = (calls: Request[]) => calls.filter((call) => new URL(call.url).pathname === "/en/packs")
const keyOf = (call: Request) => call.headers.get("Idempotency-Key")

const bankAnswer = (available: number, held: string | null) => ({
  headers: { "Content-Type": "application/json" },
  body: JSON.stringify({
    bank: {
      available,
      special: 0,
      openable: available,
      reserveFull: false,
      nextSpecialKind: null,
      nextAvailableAt: null,
      serverTime: new Date().toISOString(),
      nextPackSize: 5,
      nextSpecialSize: null,
    },
    held: { standard: held, special: null },
  }),
})
const secondCapsule = uncommonsHtml.replaceAll("TOKEN", "SECOND")
// What the server answers a held capsule's opening with, the next capsule to hold included.
const openingAnswer = (opened: string, available: number, next: string | null) => ({
  headers: { "Content-Type": "application/json" },
  body: JSON.stringify({
    ...heldFromHtml(opened),
    bank: { available, special: 0, openable: available, reserveFull: false, nextSpecialKind: null },
    serverTime: new Date().toISOString(),
    setTiers: [],
    goalsReached: [],
    next,
  }),
})
const dealt = (tier: string) => document.querySelectorAll(`.booster-card[data-tier=${tier}][data-dealt]`)

const toasts: CustomEvent[] = []
const collect = (event: Event) => toasts.push(event as CustomEvent)
const listenToToasts = () => window.addEventListener("gameble:toast", collect)

function withoutHeldCapsules(html: string): string {
  const page = serverTemplate(html)
  page.content.querySelectorAll("template[data-booster-target=held]").forEach((held) => held.remove())
  return templateMarkup(page)
}

describe("the booster screen's opening flow on the server markup", () => {
  afterEach(() => {
    cleanBoosterScreen()
    window.removeEventListener("gameble:toast", collect)
    toasts.length = 0
  })

  it("reveals the rest with Reveal all, announces once and focuses the next booster", async () => {
    await openBooster()
    await reveal(1)
    expect(announcements().at(-1)).toBe("Card 1: Tin Soldier — 2024. Common.")
    const revealing: boolean[] = []
    const stopListening = onGameble("gameble:opening-revealing", (detail) => revealing.push(detail.revealing))

    revealAll().click()
    await vi.advanceTimersByTimeAsync(10)
    expect(revealAll().disabled).toBe(true)
    document.querySelector<HTMLElement>(`${card(5)} .booster-card__hit`)?.click()
    await settle(60000)

    expect(document.querySelectorAll(".booster-card[data-revealed]")).toHaveLength(5)
    expect(announcements().filter((line) => line?.includes("cards revealed"))).toEqual([
      "4 cards revealed: Epic × 3, Common × 1.",
    ])
    expect(status()).toBe("complete")
    expect(document.activeElement).toBe(open())
    expect(open().textContent).toContain("Open the next one")
    expect(revealing.at(-1)).toBe(false)
    stopListening()
  })

  it("with the network cut, a held capsule deals and reveals its cards and is confirmed once the network returns", async () => {
    let cut = true
    const { calls } = await openBooster({
      "POST /en/packs": () => {
        if (cut) throw new TypeError("Failed to fetch")
        return { status: 204 }
      },
    })
    listenToToasts()
    revealAll().click()
    await settle(60000)

    expect(document.querySelectorAll(".booster-card[data-revealed]")).toHaveLength(5)
    expect(toasts).toEqual([])
    expect(reason().hidden).toBe(true)

    const attempts = openingRequests(calls).length
    cut = false
    window.dispatchEvent(new Event("online"))
    await settle(10)

    const sent = openingRequests(calls)
    expect(sent.length).toBeGreaterThan(attempts)
    expect(new Set(sent.map(keyOf)).size).toBe(1)
    expect(new URL(sent.at(-1)!.url).search).toBe("?pack=TOKEN&reserve=standard")
  })

  it("a held capsule no longer in the reserve keeps its hand, says the refusal aloud with no toast and refreshes the bank", async () => {
    const message = "That capsule is no longer available."
    const { calls } = await openBooster({
      "POST /en/packs": jsonRefusal("pack_not_available", message),
      "GET /en/booster": { headers: { "Content-Type": "application/json" }, body: "{}" },
    })
    listenToToasts()
    await settle(10)

    expect(document.querySelectorAll(".booster-card[data-dealt]")).toHaveLength(5)
    expect(announcements()).toContain(message)
    expect(toasts).toEqual([])
    expect(calls.some((call) => call.method === "GET" && new URL(call.url).pathname === "/en/booster.json")).toBe(true)
  })

  it("with no held capsule, a refusal deals nothing and says why, inline, in a toast and aloud", async () => {
    const message = "No capsule is available to open."
    await mountBooster({ "POST /en/packs": jsonRefusal("no_pack_available", message) }, withoutHeldCapsules(pageHtml))
    listenToToasts()

    activateCanister()
    await settle(10)

    expect(reason().textContent).toContain(message)
    expect(toasts).toHaveLength(1)
    expect(toasts[0].detail.tone).toBe("alert")
    expect(toasts[0].detail.title).toMatch(/opening cancelled/i)
    expect(toasts[0].detail.message).toBe(message)
    expect(announcements()).toContain(message)
    expect(status()).toBe("waiting")
    expect(document.querySelectorAll(".booster-card")).toHaveLength(0)
  })

  it("with no held capsule, a lost answer says the capsule is safe and the next activation sends the same key", async () => {
    let lost = true
    const { calls } = await mountBooster(
      {
        "POST /en/packs": () => {
          if (lost) {
            lost = false
            throw new TypeError("Failed to fetch")
          }
          return jsonRefusal("no_pack_available", "No capsule.")
        },
      },
      withoutHeldCapsules(pageHtml),
    )
    listenToToasts()

    activateCanister()
    await settle(10)

    expect(reason().hidden).toBe(false)
    expect(toasts).toHaveLength(1)
    expect(toasts[0].detail.title).toBeUndefined()
    expect(status()).toBe("sealed")

    activateCanister()
    await settle(10)

    const sent = openingRequests(calls)
    expect(sent).toHaveLength(2)
    expect(keyOf(sent[0])).toBeTruthy()
    expect(keyOf(sent[1])).toBe(keyOf(sent[0]))
  })

  it("docks the next capsule under a new key, and says the reserve is empty at zero", async () => {
    const { calls } = await openBooster({
      "POST /en/packs": (request) =>
        new URL(request.url).searchParams.get("pack") === "SECOND"
          ? openingAnswer(secondCapsule, 0, null)
          : openingAnswer(heldHtml, 1, secondCapsule),
    })
    await settle(10)
    revealAll().click()
    await settle(60000)
    expect(status()).toBe("complete")
    expect(open().disabled).toBe(false)

    open().click()
    await settle()

    expect(dealt("uncommon")).toHaveLength(5)
    expect(dealt("common")).toHaveLength(0)
    expect(new Set(openingRequests(calls).map(keyOf)).size).toBe(2)

    revealAll().click()
    await settle(60000)

    expect(open().textContent).toContain("Reserve empty")
    expect(open().disabled).toBe(true)
  }, 20_000)

  it("brings the canister once the countdown ends, without a visit, and opens it with the network cut", async () => {
    const now = Date.now()
    const waiting = waitingHtml
      .replace('data-next-available-at="TIME"', `data-next-available-at="${new Date(now + 5000).toISOString()}"`)
      .replace('data-server-time="TIME"', `data-server-time="${new Date(now).toISOString()}"`)
    const { turbo } = await mountBooster(
      {
        "GET /en/booster.json": () => bankAnswer(1, uncommonsHtml),
        "POST /en/packs": () => {
          throw new TypeError("Failed to fetch")
        },
      },
      waiting,
    )
    expect(document.querySelector<HTMLElement>(".booster__empty")?.hidden).toBe(false)
    expect(open().disabled).toBe(true)

    await settle(7000)

    expect(status()).toBe("sealed")
    expect(open().textContent).toContain("Open the capsule")
    expect(turbo.visit).not.toHaveBeenCalled()
    activateCanister()
    await settle()
    expect(dealt("uncommon")).toHaveLength(5)
  })
})
