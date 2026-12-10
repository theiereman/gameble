import { beforeEach, describe, expect, it, vi } from "vitest"
import cardDetail from "../../../test/frontend_fixtures/card_detail_share.html?raw"
import { useFakeTimers } from "../test/fake_timers"
import { mount } from "../test/mount"
import DialogController from "./dialog_controller"
import DialogOpenerController from "./dialog_opener_controller"
import ShareController from "./share_controller"

const opener = () => document.querySelector<HTMLButtonElement>(".card-detail__share-button")!
const sheet = () => document.querySelector<HTMLDialogElement>("dialog#share-sheet")!
const url = () => document.querySelector<HTMLInputElement>("#share-sheet-url")!
const status = () => sheet().querySelector<HTMLElement>("[role=status]")!
const copy = () => sheet().querySelector<HTMLButtonElement>('[data-action="share#copy"]')!

const writeText = vi.fn<(text: string) => Promise<void>>()
const execCommand = vi.fn<(command: string) => boolean>()

function withClipboard(clipboard: { writeText: typeof writeText } | undefined) {
  vi.stubGlobal("isSecureContext", true)
  Object.defineProperty(navigator, "clipboard", { configurable: true, value: clipboard })
}

async function click(button: HTMLButtonElement) {
  button.click()
  await Promise.resolve()
  await Promise.resolve()
  vi.advanceTimersByTime(50)
}

const expectUrlSelected = () => {
  expect(document.activeElement).toBe(url())
  expect([url().selectionStart, url().selectionEnd]).toEqual([0, url().value.length])
}

describe("sharing a card from its detail", () => {
  beforeEach(async () => {
    useFakeTimers()
    writeText.mockReset().mockResolvedValue()
    execCommand.mockReset().mockReturnValue(true)
    document.execCommand = execCommand
    withClipboard({ writeText })
    await mount(cardDetail, {
      share: ShareController,
      dialog: DialogController,
      "dialog-opener": DialogOpenerController,
    })
  })

  it("opens the sheet and copies the link, copies it again, and gives the focus back once closed", async () => {
    await click(opener())

    expect(sheet().open).toBe(true)
    expect(writeText).toHaveBeenCalledWith(url().value)
    expect(status().textContent).toBe("Link copied")

    writeText.mockClear()
    await click(copy())
    expect(writeText).toHaveBeenCalledWith(url().value)

    sheet().close()
    expect(document.activeElement).toBe(opener())
  })

  it("selects the link and copies it by execCommand without a clipboard, or tells the player to", async () => {
    withClipboard(undefined)
    execCommand.mockReturnValue(false)

    await click(opener())
    expect(status().textContent).toBe("Press Ctrl+C to copy")
    expectUrlSelected()

    execCommand.mockReturnValue(true)
    await click(copy())
    expect(execCommand).toHaveBeenCalledWith("copy")
    expect(status().textContent).toBe("Link copied")
  })

  it("falls back to execCommand when the browser refuses the clipboard", async () => {
    writeText.mockRejectedValue(new Error("denied"))
    execCommand.mockReturnValue(false)

    await click(opener())

    expect(status().textContent).toBe("Press Ctrl+C to copy")
    expectUrlSelected()
  })
})
