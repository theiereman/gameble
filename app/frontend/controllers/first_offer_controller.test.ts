// @vitest-environment happy-dom
import { beforeEach, describe, expect, it, vi } from "vitest"
import offerHtml from "../../../test/frontend_fixtures/guided_duel_offer.html?raw"
import { mount } from "../test/mount"
import BottomSheetController from "./bottom_sheet_controller"
import FirstOfferController from "./first_offer_controller"

const visit = () => mount(offerHtml, { "first-offer": FirstOfferController, "bottom-sheet": BottomSheetController })
const sheet = () => document.querySelector<HTMLDialogElement>("#guided-duel-offer")!

describe("the guided duel offered on a first visit", () => {
  beforeEach(() => localStorage.clear())

  it("opens by itself once, then only waits behind its button", async () => {
    await visit()
    await vi.waitFor(() => expect(sheet().open).toBe(true))

    document.body.replaceChildren()
    await visit()
    await Promise.resolve()
    expect(sheet().open).toBe(false)
  })
})
