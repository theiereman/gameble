// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import packsChip from "../../../test/frontend_fixtures/packs_chip.html?raw"
import noneLeft from "../../../test/frontend_fixtures/missions_none_left.html?raw"
import waitingOnly from "../../../test/frontend_fixtures/missions_waiting.html?raw"
import twoLeft from "../../../test/frontend_fixtures/missions_two_left.html?raw"
import { serverTemplate } from "../lib/server_html"
import { mount } from "../test/mount"
import { stubGeometry } from "../test/polyfills"
import BonusArcController from "./bonus_arc_controller"

const BANK = { available: 9, special: 1, reserveFull: false, nextAvailableAt: null, serverTime: "2026-12-25T12:00:00Z" }

const flyers = () => document.querySelectorAll(".bonus-arc")
const line = (key: string) => document.querySelector<HTMLElement>(`#missions [data-mission-line="${key}"]`)!

function collected(key: string, markedOn = `[data-mission-line="${key}"]`) {
  const templateContent = serverTemplate(noneLeft).content
  const marker = templateContent.querySelector<HTMLElement>(markedOn)!
  marker.dataset.missionLine = key
  marker.dataset.bonusArcCollected = ""
  marker.dataset.bonusArcBank = JSON.stringify(BANK)
  document.dispatchEvent(new CustomEvent("turbo:before-stream-render", { detail: { newStream: { templateContent } } }))
}

describe("the canister flying from a collected line to the special reserve", () => {
  const animate = vi.fn(
    (_frames: Keyframe[]) => ({ cancel: vi.fn(), addEventListener: vi.fn() }) as unknown as Animation,
  )

  beforeEach(async () => {
    vi.useFakeTimers()
    animate.mockClear()
    await mount(
      `<span data-controller="bonus-arc" data-action="turbo:before-stream-render@document->bonus-arc#render"></span>
       ${packsChip}${twoLeft}`,
      { "bonus-arc": BonusArcController },
    )
    Element.prototype.animate = animate as unknown as typeof Element.prototype.animate
    stubGeometry(document.getElementById("special-chip")!, { left: 900, top: 10, width: 40, height: 20 })
    stubGeometry(line("daily_capsule").querySelector(".button")!, { left: 100, top: 200, width: 80, height: 44 })
    stubGeometry(line("capsules").querySelector(".button")!, { left: 100, top: 300, width: 80, height: 44 })
  })

  afterEach(() => {
    delete document.documentElement.dataset.motion
  })

  it.each([
    ["daily_capsule", "translate(128px, 210px)"],
    ["capsules", "translate(128px, 310px)"],
  ])("flies once from the button of %s", (key, from) => {
    collected(key)

    expect(flyers()).toHaveLength(1)
    expect(animate).toHaveBeenCalledOnce()
    expect(animate.mock.calls[0]?.[0][0]?.transform).toContain(from)
  })

  it("flies once from the waiting line's button, for all the capsules it collected", () => {
    document.getElementById("missions")!.replaceWith(serverTemplate(waitingOnly).content)
    stubGeometry(line("waiting").querySelector(".button")!, { left: 100, top: 400, width: 80, height: 44 })

    collected("waiting", "#missions")

    expect(flyers()).toHaveLength(1)
    expect(animate.mock.calls[0]?.[0][0]?.transform).toContain("translate(128px, 410px)")
  })

  it.each(["daily_capsule", "capsules"])(
    "does not fly for %s with reduced motion, and still announces the reserve",
    (key) => {
      document.documentElement.dataset.motion = "reduced"
      const announced = vi.fn()
      window.addEventListener("gameble:bank-changed", announced, { once: true })

      collected(key)
      vi.runAllTimers()

      expect(flyers()).toHaveLength(0)
      expect(animate).not.toHaveBeenCalled()
      expect(announced).toHaveBeenCalledOnce()
    },
  )
})
