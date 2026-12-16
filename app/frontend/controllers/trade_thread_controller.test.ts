// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import thread from "../../../test/frontend_fixtures/trade_thread.html?raw"
import { mount } from "../test/mount"
import TradeThreadController from "./trade_thread_controller"

const list = () => document.querySelector<HTMLElement>("[data-trade-thread-target=messages]")!
const form = () => document.querySelector<HTMLFormElement>("form")!
const field = () => document.querySelector<HTMLTextAreaElement>("textarea")!

function layout(scrollHeight: number, clientHeight: number) {
  Object.defineProperty(list(), "scrollHeight", { configurable: true, value: scrollHeight })
  Object.defineProperty(list(), "clientHeight", { configurable: true, value: clientHeight })
}

const keydown = (init: KeyboardEventInit) =>
  field().dispatchEvent(new KeyboardEvent("keydown", { bubbles: true, cancelable: true, ...init }))

const addMessage = async () => {
  list().append(document.createElement("li"))
  await Promise.resolve()
}

describe("the thread under a trade on the server markup", () => {
  beforeEach(async () => {
    await mount(thread, { "trade-thread": TradeThreadController })
    form().requestSubmit = vi.fn()
  })

  afterEach(() => {
    vi.restoreAllMocks()
  })

  it("sends with Ctrl or Cmd and Enter and leaves a plain Enter to add a line", () => {
    keydown({ key: "Enter" })
    expect(form().requestSubmit).not.toHaveBeenCalled()

    keydown({ key: "Enter", ctrlKey: true })
    keydown({ key: "Enter", metaKey: true })
    expect(form().requestSubmit).toHaveBeenCalledTimes(2)
  })

  it("follows a new message while the reader is at the bottom", async () => {
    layout(500, 200)
    list().scrollTop = 300
    list().dispatchEvent(new Event("scroll"))

    await addMessage()

    expect(list().scrollTop).toBe(500)
  })

  it("stays where the reader scrolled to when a message arrives", async () => {
    layout(500, 200)
    list().scrollTop = 40
    list().dispatchEvent(new Event("scroll"))

    await addMessage()

    expect(list().scrollTop).toBe(40)
  })
})
