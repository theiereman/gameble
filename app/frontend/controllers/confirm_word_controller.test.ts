// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import dialogHtml from "../../../test/frontend_fixtures/delete_dialog.html?raw"
import { mount } from "../test/mount"
import ConfirmWordController from "./confirm_word_controller"

const field = () => document.querySelector<HTMLInputElement>("[data-confirm-word-target=field]")!
const submit = () => document.querySelector<HTMLButtonElement>("[data-confirm-word-target=submit]")!

function enter(value: string, inputType = "insertText") {
  field().value = value
  field().dispatchEvent(new InputEvent("input", { bubbles: true, inputType }))
}

describe("the delete dialog's confirmation word on the server markup", () => {
  it("allows the deletion only once the word is typed or pasted, whatever its case", async () => {
    await mount(dialogHtml, { "confirm-word": ConfirmWordController })
    expect(submit().disabled).toBe(true)

    enter("suppr")
    expect(submit().disabled).toBe(true)
    enter("supprimer")
    expect(submit().disabled).toBe(false)
    enter("")
    expect(submit().disabled).toBe(true)
    enter("Supprimer", "insertFromPaste")
    expect(submit().disabled).toBe(false)
  })
})
