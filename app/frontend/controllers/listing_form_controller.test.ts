// @vitest-environment happy-dom
import { Application } from "@hotwired/stimulus"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { LIVE_DELAY } from "../lib/annonce"
import { serverTemplate } from "../lib/server_html"
import ListingFieldsController from "./listing_fields_controller"
import ListingFormController from "./listing_form_controller"
import ListingSummaryController from "./listing_summary_controller"

const STRINGS = JSON.stringify({
  amount: "%{amount} PiCoins",
  invalidPrice: "Enter a whole number of PiCoins, above zero.",
  minimumHint: "At least %{amount} for a %{rarity}",
  minimumRefusal: "At least %{amount} for a %{rarity}.",
  opening: "With these orders, the auction starts at %{amount}, led by a buy order.",
  orderLeft: "The order at %{amount} stays open.",
  stampShort: "You are short of %{amount} PiCoins for the stamp.",
  status: "You receive %{amount} PiCoins",
  step: "Step %{step} of 2",
}).replaceAll('"', "&quot;")

const cell = (ref: string, orders = ""): string => `
  <div data-listing-form-target="cell" data-ref="${ref}" data-title="${ref}" data-rarity="rare" data-rarity-name="rare" data-season="1"
      data-free="1" data-minimum="78" data-stamp="20" data-orders="${orders}"></div>
  ${orders ? `<template data-listing-form-target="ordersTemplate" data-ref="${ref}"><p class="sale-orders">2 buy orders</p></template>` : ""}`

const SLOT_OFFER = "https://gameble.test/en/slots/sales/11"

const SUBMIT = `<button type="submit" class="button button--primary">PUT UP FOR SALE <span data-listing-summary-target="submitStamp"></span></button>`

const slotOfferLink = (chosen: string): string =>
  `<a id="slot-offer" class="button button--primary" href="${SLOT_OFFER}${chosen ? `?ref=${encodeURIComponent(chosen)}` : ""}" data-listing-summary-target="slotOffer">BUY SLOT 11</a>`

type Page = { chosen?: string; slotsFull?: boolean }

// A div stands for the form: happy-dom hands Stimulus a proxied form element its targets never match.
const markup = ({ chosen = "", slotsFull = false }: Page): string => `
  <div id="listing-form" data-controller="listing-form" data-action="submit->listing-form#submit"
      data-listing-form-locale-value="en" data-listing-form-basis-points-value="1000" data-listing-form-increment-value="500" data-listing-form-open-value="true"
      data-listing-form-available-value="500" data-listing-form-strings-value="${STRINGS}"
      data-listing-form-listing-fields-outlet="#listing-form [data-controller~='listing-fields']"
      data-listing-form-listing-summary-outlet="#listing-form [data-controller~='listing-summary']">
    <input type="hidden" name="ref" value="${chosen}" data-listing-form-target="ref">
    ${cell("alpha:1", "400,300")}${cell("beta:1")}
    <div class="sale-fields" data-controller="listing-fields">
      <input name="starting_price" value="" data-listing-fields-target="start" data-listing-form-target="start">
      <div data-listing-fields-target="ordersSlot" data-ref=""></div>
      <p data-listing-fields-target="hint"></p>
      <p data-listing-fields-target="openingLine" hidden></p>
      <p data-listing-fields-target="leftLine" hidden></p>
      <p role="status" data-listing-fields-target="status"></p>
      <p id="sale-start-error" data-listing-fields-target="startError" hidden></p>
      <p data-listing-fields-target="durationError" hidden></p>
    </div>
    <div data-controller="listing-summary" data-listing-summary-locale-value="en" data-listing-summary-accessible-value="%{amount} PiCoins">
      <span data-listing-summary-target="stampLine"></span><span data-listing-summary-target="stamp"></span>
      <p data-listing-summary-target="short" hidden><span data-listing-summary-target="shortText"></span></p>
      <span data-listing-summary-target="commission"></span><span data-listing-summary-target="received"></span>
      ${slotsFull ? slotOfferLink(chosen) : SUBMIT}
      <p data-listing-summary-target="status"></p>
    </div>
  </div>`

let application: Application

async function mount(page: Page = {}): Promise<void> {
  document.body.replaceChildren(serverTemplate(markup(page)).content)
  application = new Application()
  application.register("listing-form", ListingFormController)
  application.register("listing-fields", ListingFieldsController)
  application.register("listing-summary", ListingSummaryController)
  application.start()
  await new Promise((resolve) => setTimeout(resolve, 0))
}

const form = (): ListingFormController =>
  application.getControllerForElementAndIdentifier(
    document.querySelector("#listing-form")!,
    "listing-form",
  ) as ListingFormController
const target = (name: string): HTMLElement =>
  document.querySelector<HTMLElement>(`[data-listing-fields-target=${name}]`)!
const slotOffer = (): HTMLAnchorElement => document.querySelector<HTMLAnchorElement>("#slot-offer")!

const choose = (ref: string): void => form().chosen(new CustomEvent("chosen", { detail: { ref } }))

function submit(): Event {
  const event = new Event("submit", { cancelable: true, bubbles: true })
  document.querySelector("#listing-form")!.dispatchEvent(event)
  return event
}

afterEach(() => {
  application.stop()
  vi.useRealTimers()
})

function typeStart(value: string): void {
  const input = target("start") as HTMLInputElement
  input.value = value
  input.dispatchEvent(new Event("input", { bubbles: true }))
  form().typed(new CustomEvent("typed", { detail: { field: "start", value } }))
}

describe("the listing button", () => {
  beforeEach(() => mount())

  it("submits a starting price the edition accepts", () => {
    choose("alpha:1")

    expect(submit().defaultPrevented).toBe(false)
  })

  it("refuses an empty starting price and shows why", () => {
    choose("beta:1")

    expect(submit().defaultPrevented).toBe(true)
    expect(document.querySelector("#sale-start-error")?.hasAttribute("hidden")).toBe(false)
  })

  it("still validates a starting price under the minimum on an edition with orders", () => {
    choose("alpha:1")
    typeStart("50")

    expect(submit().defaultPrevented).toBe(true)
  })

  it("submits nothing before an edition is chosen", () => {
    expect(submit().defaultPrevented).toBe(true)
  })
})

describe("the slot offer standing for the listing button", () => {
  it("keeps the copy the page was drawn with", async () => {
    await mount({ chosen: "alpha:1", slotsFull: true })

    expect(slotOffer().href).toBe(`${SLOT_OFFER}?ref=alpha%3A1`)
  })

  it("follows the chosen copy", async () => {
    await mount({ slotsFull: true })
    expect(slotOffer().href).toBe(SLOT_OFFER)

    choose("alpha:1")
    expect(slotOffer().href).toBe(`${SLOT_OFFER}?ref=alpha%3A1`)

    choose("beta:1")
    expect(slotOffer().href).toBe(`${SLOT_OFFER}?ref=beta%3A1`)
  })

  it("takes the focus Enter sends past the duration", async () => {
    await mount({ slotsFull: true })

    form().entered(new CustomEvent("entered", { detail: { field: "duration" } }))

    expect(document.activeElement).toBe(slotOffer())
  })
})

describe("orders turning into bids", () => {
  beforeEach(() => mount())

  it("draws the orders block, prefills the start at the lowest order and says where the auction starts", () => {
    choose("alpha:1")

    expect(target("ordersSlot").textContent).toBe("2 buy orders")
    expect((target("start") as HTMLInputElement).value).toBe("300")
    expect(target("openingLine").textContent).toBe("With these orders, the auction starts at 315, led by a buy order.")
    expect(target("leftLine").hidden).toBe(true)
  })

  it("follows the typed start and names the orders it leaves open", () => {
    choose("alpha:1")
    typeStart("350")

    expect(target("openingLine").textContent).toBe("With these orders, the auction starts at 350, led by a buy order.")
    expect(target("leftLine").textContent).toBe("The order at 300 stays open.")
  })

  it("posts the opening lines to the status region once, after the typing stops, and only when they changed", () => {
    choose("alpha:1")
    vi.useFakeTimers()
    const posts = new MutationObserver(() => {})
    posts.observe(target("status"), { childList: true })

    for (const value of ["35", "350", "360"]) {
      typeStart(value)
      vi.advanceTimersByTime(LIVE_DELAY / 2 - 50)
    }
    expect(posts.takeRecords()).toHaveLength(0)

    vi.advanceTimersByTime(LIVE_DELAY)
    expect(posts.takeRecords()).toHaveLength(1)
    expect(target("status").textContent).toBe(
      "With these orders, the auction starts at 360, led by a buy order. The order at 300 stays open.",
    )

    typeStart("360")
    vi.advanceTimersByTime(1000)
    expect(posts.takeRecords()).toHaveLength(0)
  })

  it("says nothing for an edition without orders", () => {
    choose("beta:1")

    expect(target("ordersSlot").textContent).toBe("")
    expect((target("start") as HTMLInputElement).value).toBe("")
    expect(target("openingLine").hidden).toBe(true)
  })
})
