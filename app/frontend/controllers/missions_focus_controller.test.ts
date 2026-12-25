// @vitest-environment happy-dom
import { beforeEach, describe, expect, it } from "vitest"
import allDone from "../../../test/frontend_fixtures/missions_all_done.html?raw"
import bothSections from "../../../test/frontend_fixtures/missions_both_sections.html?raw"
import doneFolded from "../../../test/frontend_fixtures/missions_done.html?raw"
import noneLeft from "../../../test/frontend_fixtures/missions_none_left.html?raw"
import oneLeft from "../../../test/frontend_fixtures/missions_one_left.html?raw"
import twoLeft from "../../../test/frontend_fixtures/missions_two_left.html?raw"
import waitingOnly from "../../../test/frontend_fixtures/missions_waiting.html?raw"
import weekLeft from "../../../test/frontend_fixtures/missions_week_left.html?raw"
import { serverTemplate } from "../lib/server_html"
import { mount } from "../test/mount"
import MissionsFocusController from "./missions_focus_controller"

const HUB_ACTIONS = [
  "submit->missions-focus#pressed",
  "turbo:before-stream-render@document->missions-focus#streamed",
  "turbo:before-render@document->missions-focus#leaving",
  "turbo:morph@document->missions-focus#morphed",
].join(" ")

type StreamDetail = { newStream: HTMLElement; render: (stream: HTMLElement) => Promise<void> | void }

const panel = () => document.getElementById("missions")!
const button = (line: string) => panel().querySelector<HTMLButtonElement>(`[data-mission-line="${line}"] .button`)
const section = (name: string) => panel().querySelector<HTMLElement>(`[data-missions-section="${name}"]`)!
const fold = (name: string) => section(name).querySelector<HTMLButtonElement>(".hub-fold")!
const elsewhere = () => document.getElementById("elsewhere")!

const show = (html: string) => panel().replaceWith(serverTemplate(html).content)

const openHub = (html: string) =>
  mount(
    `<div data-controller="missions-focus" data-action="${HUB_ACTIONS}">${html}</div><button id="elsewhere">x</button>`,
    { "missions-focus": MissionsFocusController },
  )

function press(line: string) {
  const pressed = button(line)!
  pressed.focus()
  pressed.closest("form")!.dispatchEvent(new Event("submit", { bubbles: true, cancelable: true }))
  pressed.disabled = true
}

async function stream(html: string, target = "missions") {
  const newStream = document.createElement("turbo-stream")
  newStream.setAttribute("target", target)
  const detail: StreamDetail = { newStream, render: () => (target === "missions" ? show(html) : undefined) }
  document.dispatchEvent(new CustomEvent("turbo:before-stream-render", { detail }))
  await detail.render(newStream)
}

describe("the focus after a capsule is collected from the Missions panel", () => {
  beforeEach(() => openHub(twoLeft))

  it("goes to the next capsule to collect", async () => {
    press("daily_capsule")
    await stream(oneLeft)

    expect(button("capsules")).not.toBeNull()
    expect(document.activeElement).toBe(button("capsules"))
  })

  it("goes to the section's head when none is left", async () => {
    press("capsules")
    await stream(noneLeft)

    expect(document.activeElement).toBe(panel().querySelector("[data-missions-head]"))
  })

  it("goes to the head's fold button once the whole section is collected", async () => {
    press("capsules")
    await stream(doneFolded)

    expect(document.activeElement).toBe(panel().querySelector(".hub-fold"))
  })

  it("stays on the button pressed when the collection is refused", async () => {
    press("capsules")
    await stream(twoLeft)

    expect(document.activeElement).toBe(button("capsules"))
  })

  it("does not move for a stream nobody pressed for, nor for another target", async () => {
    elsewhere().focus()
    await stream(oneLeft)
    expect(document.activeElement).toBe(elsewhere())

    press("capsules")
    elsewhere().focus()
    await stream("", "packs-chip")
    expect(document.activeElement).toBe(elsewhere())
  })
})

const refresh = (html: string) => {
  document.dispatchEvent(new Event("turbo:before-render"))
  show(html)
  document.dispatchEvent(new Event("turbo:morph"))
}

describe("the focus across a refresh of the hub", () => {
  beforeEach(() => openHub(twoLeft))

  it("goes to the section's head when the day changes under a focused button", () => {
    button("capsules")!.focus()
    refresh(noneLeft)

    expect(document.activeElement).toBe(panel().querySelector("[data-missions-head]"))
  })

  it("does not move when it was elsewhere", () => {
    elsewhere().focus()
    refresh(noneLeft)

    expect(document.activeElement).toBe(elsewhere())
  })
})

describe("the line of waiting capsules", () => {
  it("gives way to the panel's next capsule once collected", async () => {
    await openHub(waitingOnly)
    press("waiting")
    await stream(twoLeft)

    expect(document.activeElement).toBe(button("daily_capsule"))
  })

  it.each([
    [
      "it is collected",
      () => {
        press("waiting")
        return stream(noneLeft)
      },
    ],
    [
      "a refresh takes it away",
      () => {
        button("waiting")!.focus()
        return refresh(noneLeft)
      },
    ],
  ])("gives way to the first section's head when %s and no capsule is left", async (_change, change) => {
    await openHub(waitingOnly)
    await change()

    expect(document.activeElement).toBe(panel().querySelector("[data-missions-head]"))
  })

  it("keeps its focus when the collection is refused", async () => {
    await openHub(waitingOnly)
    press("waiting")
    await stream(waitingOnly)

    expect(button("waiting")).not.toBeNull()
    expect(document.activeElement).toBe(button("waiting"))
  })

  it("is the next capsule after the last one of the sections", async () => {
    await openHub(twoLeft)
    press("capsules")
    await stream(waitingOnly)

    expect(document.activeElement).toBe(button("waiting"))
  })

  it("does not take the focus when it appears at the change", async () => {
    await openHub(twoLeft)
    elsewhere().focus()
    refresh(waitingOnly)

    expect(button("waiting")).not.toBeNull()
    expect(document.activeElement).toBe(elsewhere())
  })
})

describe("the day's and the week's sections side by side", () => {
  it("goes from the day's last capsule to the week's", async () => {
    await openHub(bothSections)
    press("capsules")
    await stream(weekLeft)

    expect(button("weekly_capsules")).not.toBeNull()
    expect(document.activeElement).toBe(button("weekly_capsules"))
  })

  it("goes from the week's last capsule to the one left in the day's", async () => {
    await openHub(bothSections)
    press("weekly_capsules")
    await stream(twoLeft)

    expect(document.activeElement).toBe(button("daily_capsule"))
  })

  it("goes to the head of the section pressed when none is left in either", async () => {
    await openHub(weekLeft)
    press("weekly_capsules")
    await stream(allDone)

    expect(document.activeElement).toBe(fold("weekly"))
  })

  it("goes to the week's head when the hub refreshes under one of its buttons", async () => {
    await openHub(weekLeft)
    button("weekly_capsules")!.focus()
    refresh(allDone)

    expect(document.activeElement).toBe(fold("weekly"))
  })

  it.each([
    ["a collection", () => stream(allDone)],
    ["a refresh", () => refresh(allDone)],
  ])("keeps the section the player unfolded open through %s, and the other folded", async (_change, change) => {
    await openHub(weekLeft)
    fold("daily").setAttribute("aria-expanded", "true")
    await change()

    expect(fold("daily").getAttribute("aria-expanded")).toBe("true")
    expect(fold("weekly").getAttribute("aria-expanded")).toBe("false")
  })
})
