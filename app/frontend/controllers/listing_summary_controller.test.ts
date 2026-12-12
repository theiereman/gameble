// @vitest-environment happy-dom
import { Application } from "@hotwired/stimulus"
import { afterEach, describe, expect, it } from "vitest"
import type { SummaryView } from "../lib/listing_form_view"
import { serverTemplate } from "../lib/server_html"
import ListingSummaryController from "./listing_summary_controller"

const SLOT_OFFER = "https://gameble.test/en/slots/sales/11"

const amount = (target: string): string =>
  `<span class="picoin-amount" role="img" data-listing-summary-target="${target}"><span class="picoin-amount__figure">0</span></span>`

const SUBMIT = `<button type="submit" class="button button--primary">PUT UP FOR SALE · ${amount("submitStamp")}</button>`

const OFFER = `<a id="slot-offer" class="button button--primary" href="${SLOT_OFFER}" data-listing-summary-target="slotOffer">BUY SLOT 11</a>`

const markup = (action: string): string => `
  <div id="summary" data-controller="listing-summary" data-listing-summary-locale-value="en" data-listing-summary-accessible-value="%{amount} PiCoins">
    <span data-listing-summary-target="stampLine">${amount("stamp")}</span>
    <p data-listing-summary-target="short" hidden><span data-listing-summary-target="shortText"></span></p>
    ${amount("commission")}${amount("received")}
    ${action}
    <p role="status" data-listing-summary-target="status"></p>
  </div>`

const view = (over: Partial<SummaryView> = {}): SummaryView => ({
  stamp: 500,
  commission: 130,
  received: 1_170,
  disabled: false,
  shortfall: null,
  status: "",
  ...over,
})

let application: Application

async function mount(action: string): Promise<ListingSummaryController> {
  document.body.replaceChildren(serverTemplate(markup(action)).content)
  application = new Application()
  application.register("listing-summary", ListingSummaryController)
  application.start()
  await new Promise((resolve) => setTimeout(resolve, 0))
  return application.getControllerForElementAndIdentifier(
    document.querySelector("#summary")!,
    "listing-summary",
  ) as ListingSummaryController
}

const label = (target: string): string | null =>
  document.querySelector(`[data-listing-summary-target=${target}]`)!.getAttribute("aria-label")
const button = (): HTMLButtonElement => document.querySelector<HTMLButtonElement>("button[type=submit]")!
const slotOffer = (): HTMLAnchorElement => document.querySelector<HTMLAnchorElement>("#slot-offer")!

afterEach(() => {
  application.stop()
})

describe("the sale summary with its listing button", () => {
  it("writes the stamp on the button and follows the view to disable it", async () => {
    const summary = await mount(SUBMIT)

    summary.render(view({ disabled: true }))
    expect(label("submitStamp")).toBe("500 PiCoins")
    expect(button().disabled).toBe(true)

    summary.render(view())
    expect(button().disabled).toBe(false)
  })

  it("gives the button the focus and has no offer to aim", async () => {
    const summary = await mount(SUBMIT)

    summary.aimSlotOffer("alpha:1")
    summary.focusSubmit()

    expect(document.activeElement).toBe(button())
  })
})

describe("the sale summary with the slot offer standing for the button", () => {
  it("draws its lines without a stamp to write on a button", async () => {
    const summary = await mount(OFFER)

    summary.render(view({ shortfall: "You are short of 380 PiCoins for the stamp." }))

    expect(label("stamp")).toBe("500 PiCoins")
    expect(label("received")).toBe("1,170 PiCoins")
    expect(document.querySelector<HTMLElement>("[data-listing-summary-target=short]")!.hidden).toBe(false)
  })

  it("aims the offer at the chosen copy, and at none once the choice is dropped", async () => {
    const summary = await mount(OFFER)

    summary.aimSlotOffer("alpha:1")
    expect(slotOffer().href).toBe(`${SLOT_OFFER}?ref=alpha%3A1`)

    summary.aimSlotOffer("beta:1")
    expect(slotOffer().href).toBe(`${SLOT_OFFER}?ref=beta%3A1`)

    summary.aimSlotOffer(null)
    expect(slotOffer().href).toBe(SLOT_OFFER)
  })

  it("gives the offer the focus", async () => {
    const summary = await mount(OFFER)

    summary.focusSubmit()

    expect(document.activeElement).toBe(slotOffer())
  })
})
