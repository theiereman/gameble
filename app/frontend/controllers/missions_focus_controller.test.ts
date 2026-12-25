// @vitest-environment happy-dom
import { beforeEach, describe, expect, it } from "vitest"
import doneFolded from "../../../test/frontend_fixtures/missions_done.html?raw"
import noneLeft from "../../../test/frontend_fixtures/missions_none_left.html?raw"
import oneLeft from "../../../test/frontend_fixtures/missions_one_left.html?raw"
import twoLeft from "../../../test/frontend_fixtures/missions_two_left.html?raw"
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

describe("the focus across a refresh of the hub", () => {
  const refresh = (html: string) => {
    document.dispatchEvent(new Event("turbo:before-render"))
    show(html)
    document.dispatchEvent(new Event("turbo:morph"))
  }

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
