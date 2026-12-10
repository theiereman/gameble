import { describe, expect, it } from "vitest"
import saleForm from "../../../test/frontend_fixtures/sale_form.html?raw"
import { mount } from "../test/mount"
import AmountFieldController from "./amount_field_controller"

const field = () => document.querySelector<HTMLInputElement>("#sale-start")!
const typed = () => [field().value, field().selectionStart]

// What the browser does to a field around one edit: it announces it, changes the value and the caret, then reports it.
function edit(inputType: string, value: string, caret: number) {
  field().dispatchEvent(new InputEvent("beforeinput", { inputType, bubbles: true }))
  field().value = value
  field().setSelectionRange(caret, caret)
  field().dispatchEvent(new InputEvent("input", { inputType, bubbles: true }))
}

describe("a starting price typed on the sale page", () => {
  it("groups its thousands as it is typed, the caret staying where the player edits", async () => {
    document.documentElement.lang = "en"
    await mount(saleForm, { "amount-field": AmountFieldController })
    field().focus()

    edit("insertText", "12345678", 8)
    expect(typed()).toEqual(["12,345,678", 10])

    // The 2 is erased in the middle, then a 9 typed where it was.
    edit("deleteContentBackward", "1,345,678", 1)
    expect(typed()).toEqual(["1,345,678", 1])
    edit("insertText", "19,345,678", 2)
    expect(typed()).toEqual(["19,345,678", 2])
  })
})
