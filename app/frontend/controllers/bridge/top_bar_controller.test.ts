// @vitest-environment happy-dom
import "@hotwired/hotwire-native-bridge"
import { describe, expect, it, vi } from "vitest"
import barHtml from "../../../../test/frontend_fixtures/native_top_bar.html?raw"
import { dispatchGameble } from "../../lib/events"
import { fakeFetch } from "../../test/fake_fetch"
import { fakeTurbo } from "../../test/fake_turbo"
import { mount } from "../../test/mount"
import TopBarController from "./top_bar_controller"

// The bridge reads the user agent as it is imported, which the test setup has already done.
class InTheApp extends TopBarController {
  static get shouldLoad() {
    return true
  }
}

type Message = { event: string; data: Record<string, unknown> }
type Bridge = { web: { setAdapter(adapter: object): void } }

const STREAM = '<turbo-stream action="replace" target="packs-chip"></turbo-stream>'
const element = <T extends HTMLElement = HTMLElement>(selector: string) => document.querySelector<T>(selector)!
const open = (id: string) => element(id).hasAttribute("data-popover-open")

// happy-dom does not know :popover-open: the polyfilled popover marks itself open with an attribute instead.
function knowOpenPopovers() {
  const asAttribute = (selector: string) => selector.replace(":popover-open", "[data-popover-open]")
  const matches = Element.prototype.matches
  const queryAll = Element.prototype.querySelectorAll
  vi.spyOn(Element.prototype, "matches").mockImplementation(function (this: Element, selector: string) {
    return matches.call(this, asAttribute(selector))
  })
  vi.spyOn(Element.prototype, "querySelectorAll").mockImplementation(function (this: Element, selector: string) {
    return queryAll.call(this, asAttribute(selector))
  })
}
const settled = () => new Promise((resolve) => setTimeout(resolve, 10))

async function mountBar() {
  knowOpenPopovers()
  const sent: Message[] = []
  ;(window as unknown as { HotwireNative: Bridge }).HotwireNative.web.setAdapter({
    platform: "ios",
    supportedComponents: ["top-bar"],
    supportsComponent: () => true,
    receive: (message: Message) => sent.push(message),
  })
  const { calls } = fakeFetch({
    "GET /en/top-bar": { headers: { "Content-Type": "text/vnd.turbo-stream.html" }, body: STREAM },
  })
  const turbo = fakeTurbo()
  // The avatar is drawn on a canvas, which happy-dom does not have: it leaves before the first report.
  await mount(barHtml, { "bridge--top-bar": InTheApp })
  document.querySelector(".player-chip__avatar")?.remove()
  await settled()
  const states = () => sent.filter((message) => message.event === "state").map((message) => message.data)
  const dialogs = () => sent.filter((message) => message.event === "dialog").map((message) => message.data.open)
  const navigations = () => sent.filter((message) => message.event === "navigate").map((message) => message.data.path)
  return { calls, turbo, states, dialogs, navigations }
}

const tap = (panel: "bell" | "menu" | null) => dispatchGameble("gameble:top-bar-panel", { panel })

describe("the native bar's bridge on the server markup", () => {
  it("reports the counts and the bell's badge again when they change, the badge empty while hidden", async () => {
    const { states } = await mountBar()
    const count = element(".bank-counter__item:not(.bank-counter__item--special) .bank-counter__count")
    const badge = element("[data-bell-target=count]")

    count.textContent = "77"
    await settled()
    expect(states().at(-1)?.standard).toBe("77")
    expect(states().at(-1)?.capsules).toBe("77")

    badge.textContent = "3"
    badge.hidden = false
    await settled()
    expect(states().at(-1)?.bell).toBe("3")

    badge.hidden = true
    await settled()
    expect(states().at(-1)?.bell).toBe("")
  })

  it("opens the bar's panel tapped, the other closing, and closes it on a second tap, a hidden bar or the screen coming back", async () => {
    await mountBar()
    tap("bell")
    expect(open("#bell-panel")).toBe(true)
    tap("bell")
    expect(open("#bell-panel")).toBe(false)

    tap("bell")
    tap("menu")
    expect(open("#bell-panel")).toBe(false)
    expect(open("#player-menu")).toBe(true)
    tap(null)
    expect(open("#player-menu")).toBe(false)

    tap("menu")
    dispatchGameble("gameble:screen-shown", null)
    expect(open("#player-menu")).toBe(false)
  })

  it("hands a panel's link to the app's navigation, and reads its values again from the server once back", async () => {
    const { calls, turbo, navigations } = await mountBar()
    tap("menu")
    const click = new MouseEvent("click", { bubbles: true, cancelable: true })

    element('#player-menu a[href="/en/settings"]').dispatchEvent(click)

    expect(click.defaultPrevented).toBe(true)
    expect(open("#player-menu")).toBe(false)
    expect(navigations()).toEqual(["/en/settings"])

    dispatchGameble("gameble:screen-shown", null)
    await vi.waitFor(() => expect(turbo.renderStreamMessage).toHaveBeenCalledExactlyOnceWith(STREAM))
    expect(calls).toHaveLength(1)
  })

  it("tells the app when a dialog opens and closes", async () => {
    const { dialogs } = await mountBar()
    expect(dialogs()).toEqual([false])
    const dialog = document.body.appendChild(document.createElement("dialog"))

    dialog.setAttribute("open", "")
    await settled()
    dialog.removeAttribute("open")
    await settled()

    expect(dialogs()).toEqual([false, true, false])
  })
})
