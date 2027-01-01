import { beforeEach, describe, expect, it } from "vitest"
import tooltip from "../../../test/frontend_fixtures/tooltip.html?raw"
import { mount } from "../test/mount"
import TooltipController from "./tooltip_controller"

const PAGE = `
  <button id="first" data-tip="First tip"><span id="inside">i</span></button>
  <button id="second" data-tip="Second tip">i</button>
  <button id="rich" data-tip-content="odds">i</button>
  <div id="odds" hidden><p>MISSION CAPSULE</p><table><tbody><tr><th>Uncommon</th><td>80%</td></tr></tbody></table></div>
  <button id="power" data-tip="Summons 2 Recruits" data-tip-title="Squad" data-tip-hover="true">i</button>
  <button id="family" data-tip-content="synergy" data-tip-hover="true">FPS</button>
  <template id="synergy"><p>Your FPS cards gain attack.</p></template>
  <p id="elsewhere"></p>
  ${tooltip}
`

const element = (id: string) => document.getElementById(id)!
const shownTip = () => (element("tooltip").hasAttribute("data-popover-open") ? element("tooltip").textContent : null)

function point(type: string, id: string, pointerType = "mouse", relatedTarget: Element | null = document.body) {
  element(id).dispatchEvent(new PointerEvent(type, { bubbles: true, pointerType, relatedTarget }))
}

beforeEach(async () => {
  await mount(PAGE, { tooltip: TooltipController })
})

describe("the tooltip under a mouse", () => {
  it("shows the tip of what is hovered, follows to the next one and hides elsewhere", () => {
    point("pointerover", "inside")
    expect(shownTip()).toBe("First tip")

    point("pointerover", "second")
    expect(shownTip()).toBe("Second tip")

    point("pointerover", "elsewhere")
    expect(shownTip()).toBeNull()
  })

  it("hides when the mouse leaves the window and on Escape", () => {
    point("pointerover", "first")
    point("pointerout", "first", "mouse", null)
    expect(shownTip()).toBeNull()

    point("pointerover", "first")
    document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }))
    expect(shownTip()).toBeNull()
  })
})

describe("the tooltip of a host that names an element", () => {
  const panelShown = () => element("tooltip").classList.contains("tooltip--panel")

  it.each([
    ["hover", () => point("pointerover", "rich")],
    ["tap", () => point("pointerup", "rich", "touch")],
  ])("shows a copy of the element on %s, and leaves the element in place", (_, open) => {
    open()

    expect(element("tooltip").querySelector("td")?.textContent).toBe("80%")
    expect(panelShown()).toBe(true)
    expect(element("odds").querySelector("td")).not.toBeNull()
  })

  it("shows it on keyboard focus and hides it on blur", () => {
    element("rich").focus()
    expect(element("tooltip").querySelector("th")?.textContent).toBe("Uncommon")

    element("rich").blur()
    expect(shownTip()).toBeNull()
  })

  it("copies what a template holds", () => {
    point("pointerover", "family")

    expect(element("tooltip").querySelector("p")?.textContent).toBe("Your FPS cards gain attack.")
  })

  it("goes back to a plain tip on the next host", () => {
    point("pointerover", "rich")
    point("pointerover", "first")

    expect(shownTip()).toBe("First tip")
    expect(panelShown()).toBe(false)
  })
})

describe("the tooltip's title", () => {
  it("heads the tip of a host that gives one, and leaves with it", () => {
    point("pointerover", "power")
    expect(element("tooltip").dataset.title).toBe("Squad")

    point("pointerover", "first")
    expect(element("tooltip").hasAttribute("data-title")).toBe(false)
  })
})

describe("the tooltip while a button of the mouse is held", () => {
  it("stays away from what a drag passes over", () => {
    element("first").dispatchEvent(new PointerEvent("pointerover", { bubbles: true, pointerType: "mouse", buttons: 1 }))

    expect(shownTip()).toBeNull()
  })
})

describe("the tooltip under a finger", () => {
  it.each(["power", "family"])("leaves a tap on the %s to the host's own action", (id) => {
    point("pointerup", id, "touch")

    expect(shownTip()).toBeNull()
  })

  it("opens on a tap, not while a scroll passes over, and closes on a second tap or a tap elsewhere", () => {
    point("pointerover", "first", "touch")
    expect(shownTip()).toBeNull()

    point("pointerup", "first", "touch")
    expect(shownTip()).toBe("First tip")
    point("pointerup", "first", "touch")
    expect(shownTip()).toBeNull()

    point("pointerup", "second", "touch")
    point("pointerup", "elsewhere", "touch")
    expect(shownTip()).toBeNull()
  })
})
