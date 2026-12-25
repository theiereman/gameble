// @vitest-environment happy-dom
import "@hotwired/hotwire-native-bridge"
import { describe, expect, it } from "vitest"
import balanceHtml from "../../../../test/frontend_fixtures/native_balance.html?raw"
import { dispatchGameble } from "../../lib/events"
import { mount } from "../../test/mount"
import BalanceController from "./balance_controller"

// The bridge reads the user agent as it is imported, which the test setup has already done.
class InTheApp extends BalanceController {
  static get shouldLoad() {
    return true
  }
}

type Message = { event: string; data: { amount: string; name: string } }
type Bridge = { web: { setAdapter(adapter: object): void } }

const settled = () => new Promise((resolve) => setTimeout(resolve, 10))

async function mountBalance(html: string) {
  const shown: Array<Message["data"]> = []
  ;(window as unknown as { HotwireNative: Bridge }).HotwireNative.web.setAdapter({
    platform: "ios",
    supportedComponents: ["balance"],
    supportsComponent: () => true,
    receive: ({ event, data: { amount, name } }: Message) => event === "show" && shown.push({ amount, name }),
  })
  await mount(html, { "bridge--balance": InTheApp })
  await settled()
  return shown
}

describe("the balance's bridge on the server markup", () => {
  it("gives the app the balance as the page arrives, when it changes and when the screen comes back", async () => {
    const shown = await mountBalance(balanceHtml)
    expect(shown).toEqual([{ amount: "31.5k", name: "31,599 PiCoins" }])

    document.querySelector(".picoin-amount__figure")!.textContent = "20k"
    await settled()
    expect(shown.at(-1)?.amount).toBe("20k")

    dispatchGameble("gameble:screen-shown", null)
    expect(shown).toHaveLength(3)
  })

  it("empties the app's balance on a screen that has none", async () => {
    expect(await mountBalance('<div hidden data-controller="bridge--balance"></div>')).toEqual([
      { amount: "", name: "" },
    ])
  })
})
