// @vitest-environment happy-dom
import { Application } from "@hotwired/stimulus"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import ExchangesTabsController from "./exchanges_tabs_controller"
import { onGameble } from "../lib/events"
import { serverTemplate } from "../lib/server_html"

const markup = (current: string, kept: string): string => `
  <main id="main">
    <nav aria-label="Trade" data-controller="exchanges-tabs" data-exchanges-tabs-url-value="/en/exchanges/tab"
         data-exchanges-tabs-current-value="${current}" data-exchanges-tabs-kept-value="${kept}">
      <a id="friends" href="/en/trades" ${current === "friends" ? 'aria-current="page"' : ""} data-action="exchanges-tabs#follow">Between friends</a>
      <a id="market" href="/en/market" ${current === "market" ? 'aria-current="page"' : ""} data-action="exchanges-tabs#follow">Market</a>
    </nav>
    <h1 id="title" tabindex="-1">Market</h1>
  </main>`

let application: Application | undefined
let fetchMock: ReturnType<typeof vi.fn>

async function connect(current: string, kept: string): Promise<void> {
  application?.stop()
  document.body.replaceChildren(serverTemplate(markup(current, kept)).content)
  application = new Application()
  application.register("exchanges-tabs", ExchangesTabsController)
  application.start()
  await Promise.resolve()
}

beforeEach(() => {
  fetchMock = vi.fn(() => Promise.resolve(new Response(null, { status: 204 })))
  vi.stubGlobal("fetch", fetchMock)
})

afterEach(() => {
  application?.stop()
  application = undefined
  document.body.replaceChildren()
  document.documentElement.removeAttribute("data-turbo-preview")
  vi.unstubAllGlobals()
})

describe("ExchangesTabsController", () => {
  it("keeps the sub-tab shown when it differs from the kept one", async () => {
    await connect("market", "friends")

    expect(fetchMock).toHaveBeenCalledTimes(1)
    const [url, init] = fetchMock.mock.calls[0] as [string, RequestInit]
    expect(url).toBe("/en/exchanges/tab")
    expect(init.method).toBe("POST")
    expect(JSON.parse(init.body as string)).toEqual({ tab: "market" })
  })

  it("posts nothing when the sub-tab shown is already kept", async () => {
    await connect("friends", "friends")

    expect(fetchMock).not.toHaveBeenCalled()
  })

  it("posts nothing on a Turbo preview", async () => {
    document.documentElement.setAttribute("data-turbo-preview", "")
    await connect("market", "friends")

    expect(fetchMock).not.toHaveBeenCalled()
  })

  it("focuses the next screen's heading after a switch to the other sub-tab", async () => {
    await connect("friends", "friends")
    document.getElementById("market")?.addEventListener("click", (event) => event.preventDefault())
    document.getElementById("market")?.click()

    await connect("market", "friends")

    expect(document.activeElement?.id).toBe("title")
  })

  it("leaves the focus alone after a tap on the current sub-tab or a plain visit", async () => {
    await connect("friends", "friends")
    document.getElementById("friends")?.addEventListener("click", (event) => event.preventDefault())
    document.getElementById("friends")?.click()

    await connect("friends", "friends")

    expect(document.activeElement).toBe(document.body)
  })

  describe("a switch that fills the frame under the bar", () => {
    const history = { restorationIdentifier: "here", replace: vi.fn() }
    const view = { lastRenderedLocation: new URL("https://gameble.test/en/trades") }

    const tab = (name: string, current: string): string =>
      `<a id="${name}" data-tab="${name}" data-turbo-frame="exchanges-screen" data-exchanges-tabs-target="tab" href="/en/${name}"
          ${current === name ? 'aria-current="page"' : ""} data-action="click->exchanges-tabs#follow:prevent">${name}</a>`

    const currentTab = (): string | undefined => document.querySelector("[aria-current=page]")?.id

    async function mountWithFrame(): Promise<HTMLElement> {
      vi.stubGlobal("Turbo", { session: { history, view } })
      const page = `<main id="main">
        <nav aria-label="Trade" data-controller="exchanges-tabs" data-exchanges-tabs-url-value="/en/exchanges/tab"
             data-exchanges-tabs-current-value="friends" data-exchanges-tabs-kept-value="friends" data-exchanges-tabs-frame-value="exchanges-screen"
             data-action="turbo:frame-load@document->exchanges-tabs#arrive turbo:fetch-request-error@document->exchanges-tabs#stay turbo:frame-missing@document->exchanges-tabs#leave">
          ${tab("market", "friends")}${tab("friends", "friends")}
        </nav>
        <div id="exchanges-screen" src="/en/market"><h1 id="title" tabindex="-1">Market</h1><div id="inner"></div>
          <template data-exchanges-arrival="market" data-title="The market"><header data-screen-label="Market"></header></template></div>
      </main>`
      document.body.replaceChildren(serverTemplate(page).content)
      application = new Application()
      application.register("exchanges-tabs", ExchangesTabsController)
      application.start()
      await Promise.resolve()
      document.getElementById("market")?.click()
      return document.getElementById("exchanges-screen") as HTMLElement
    }

    const emit = (target: Element | null, name: string, detail = {}): boolean | undefined =>
      target?.dispatchEvent(new CustomEvent(name, { bubbles: true, cancelable: true, detail }))

    it("marks the tab at once, then takes the address, the title and the top bar of the screen that arrived", async () => {
      const bars: Array<string | undefined> = []
      const stop = onGameble("gameble:screen-replaced", ({ bar }) => bars.push(bar.dataset.screenLabel))
      const frame = await mountWithFrame()
      expect(currentTab()).toBe("market")

      emit(document.getElementById("inner"), "turbo:frame-load")
      expect(history.replace).not.toHaveBeenCalled()

      emit(frame, "turbo:frame-load")
      stop()

      expect((history.replace.mock.calls[0]?.[0] as URL).pathname).toBe("/en/market")
      expect(document.title).toBe("The market")
      expect(bars).toEqual(["Market"])
      expect(document.activeElement?.id).toBe("title")
      expect(JSON.parse((fetchMock.mock.calls[0] as [string, RequestInit])[1].body as string)).toEqual({
        tab: "market",
      })
    })

    it("marks the tab left again when the network fails", async () => {
      const frame = await mountWithFrame()

      emit(frame, "turbo:fetch-request-error")

      expect(currentTab()).toBe("friends")
    })

    it("gives the whole screen to an answer without the frame", async () => {
      const frame = await mountWithFrame()
      const visit = vi.fn()
      const response = new Response(null)

      expect(emit(frame, "turbo:frame-missing", { response, visit })).toBe(false)
      expect(visit).toHaveBeenCalledWith(response)
    })
  })
})
