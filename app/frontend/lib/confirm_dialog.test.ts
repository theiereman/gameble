// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import { askConfirmation } from "./confirm_dialog"
import { serverTemplate } from "./server_html"

describe("the confirmation dialog", () => {
  it("answers a question asked right after a cancel with the next close, not the late one of the cancel", async () => {
    document.body.replaceChildren(
      serverTemplate(`<dialog id="confirm-dialog"><p data-confirm-message></p></dialog>`).content,
    )
    const dialog = document.getElementById("confirm-dialog") as HTMLDialogElement
    const cancelled = askConfirmation("Leave?")
    const asked = askConfirmation("Leave?")

    dialog.dispatchEvent(new Event("close"))
    dialog.close("confirm")

    expect(await cancelled).toBe(false)
    expect(await asked).toBe(true)
  })
})
