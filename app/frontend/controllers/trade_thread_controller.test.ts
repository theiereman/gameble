// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import thread from "../../../test/frontend_fixtures/trade_thread.html?raw"
import { fakeFetch } from "../test/fake_fetch"
import { mount } from "../test/mount"
import TradeThreadController from "./trade_thread_controller"

const list = () => document.querySelector<HTMLElement>("[data-trade-thread-target=messages]")!
const form = () => document.querySelector<HTMLFormElement>("form.trade-thread__form")!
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

type Sight = (entries: Array<Pick<IntersectionObserverEntry, "isIntersecting" | "target">>) => void

let watched: Element | undefined
let sight: Sight

class FakeIntersectionObserver {
  constructor(callback: Sight) {
    sight = callback
  }
  observe(element: Element): void {
    watched = element
  }
  disconnect(): void {
    watched = undefined
  }
}

const scrollIntoSight = () => sight([{ isIntersecting: true, target: watched! }])

describe("the thread under a trade on the server markup", () => {
  let calls: Request[]

  beforeEach(async () => {
    vi.stubGlobal("IntersectionObserver", FakeIntersectionObserver)
    ;({ calls } = fakeFetch({ "POST /en/trades/TOKEN/messages/read": { status: 204 } }))
    await mount(thread, { "trade-thread": TradeThreadController })
    form().requestSubmit = vi.fn()
  })

  afterEach(() => {
    vi.restoreAllMocks()
    vi.unstubAllGlobals()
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

  it("tells the server the thread was read once its last message is on screen, then for each new one", async () => {
    expect(watched).toBe(list().lastElementChild)
    sight([{ isIntersecting: false, target: watched! }])
    expect(calls).toHaveLength(0)

    scrollIntoSight()
    await vi.waitFor(() => expect(calls).toHaveLength(1))
    expect(calls[0].method).toBe("POST")
    expect(watched).toBeUndefined()

    await addMessage()
    expect(watched).toBe(list().lastElementChild)
    scrollIntoSight()

    await vi.waitFor(() => expect(calls).toHaveLength(2))
  })

  it("reads a message that arrived while the page was hidden once the reader comes back", async () => {
    const visibility = vi.spyOn(document, "visibilityState", "get").mockReturnValue("hidden")
    await addMessage()
    expect(watched).toBeUndefined()

    visibility.mockReturnValue("visible")
    document.dispatchEvent(new Event("visibilitychange"))
    scrollIntoSight()

    await vi.waitFor(() => expect(calls).toHaveLength(1))
  })

  it("keeps the typed text through a refresh", () => {
    const panel = document.querySelector<HTMLElement>("#trade-thread")!
    field().value = "Still free?"
    panel.dispatchEvent(new Event("turbo:before-morph-element", { bubbles: true }))
    field().value = ""
    panel.dispatchEvent(new Event("turbo:morph-element", { bubbles: true }))

    expect(field().value).toBe("Still free?")
  })

  it("leaves the typed text read-only under the closed line when the trade ended meanwhile", () => {
    const panel = document.querySelector<HTMLElement>("#trade-thread")!
    field().value = "Another thought"
    panel.dispatchEvent(new Event("turbo:before-morph-element", { bubbles: true }))
    const unsent = document.createElement("textarea")
    unsent.hidden = true
    unsent.readOnly = true
    unsent.dataset.tradeThreadTarget = "unsent"
    form().replaceWith(unsent)
    panel.dispatchEvent(new Event("turbo:morph-element", { bubbles: true }))

    expect(unsent.hidden).toBe(false)
    expect(unsent.value).toBe("Another thought")
  })
})
