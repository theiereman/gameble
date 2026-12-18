// @vitest-environment happy-dom
import { describe, expect, it, vi } from "vitest"
import bellHtml from "../../../test/frontend_fixtures/bell.html?raw"
import linesHtml from "../../../test/frontend_fixtures/bell_lines.html?raw"
import { dispatchGameble } from "../lib/events"
import { serverTemplate } from "../lib/server_html"
import { fakeFetch } from "../test/fake_fetch"
import { mount } from "../test/mount"
import BellController from "./bell_controller"

const element = <T extends HTMLElement = HTMLElement>(selector: string) => document.querySelector<T>(selector)!
const count = () => element(".bell__count")
const label = () => element("[data-bell-target=label]").textContent
const readAll = () => element<HTMLButtonElement>(".bell__read-all")
const lines = () => [...document.querySelectorAll<HTMLElement>(".bell__line")]
const shown = () => lines().filter((line) => !line.hidden)
const reactions = () => lines().filter((line) => line.dataset.bellKey?.startsWith("reaction:"))
const settled = () => new Promise((resolve) => setTimeout(resolve, 5))

// The controller remembers, per owner, what it marked read before the frame reloads: each test is its own player.
let player = 0

// Mounts the bell and fills its frame as the server's answer to it does. The captured keys of the two reaction lines are
// alike once normalised, so each is given its own.
async function mountBell(pathname = "/en/library") {
  window.history.pushState({}, "", pathname)
  const { calls } = fakeFetch({ "POST /en/bell/reads": { status: 204 } })
  player += 1
  await mount(bellHtml.replace('data-bell-owner-value="TOKEN"', `data-bell-owner-value="player-${player}"`), {
    bell: BellController,
  })
  const frame = element("turbo-frame#bell-items") as HTMLElement & { reload: () => void }
  frame.reload = vi.fn()
  frame.replaceChildren(...serverTemplate(linesHtml).content.firstElementChild!.children)
  await settled()
  reactions().forEach((line, index) => {
    line.dataset.bellKey = `reaction:${index}`
    line.querySelector<HTMLElement>("a")!.dataset.bellKeyParam = `reaction:${index}`
  })
  return { calls, frame }
}

const sentKeys = async (calls: Request[]) =>
  (await Promise.all(calls.map((call) => call.clone().json()))).flatMap((body) => body.keys)

function follow(line: HTMLElement) {
  const link = line.querySelector("a")!
  link.addEventListener("click", (event) => event.preventDefault(), { once: true })
  link.click()
}

describe("the header's bell on the server markup", () => {
  it("counts the lines unseen and says so", async () => {
    await mountBell()
    expect(shown()).toHaveLength(5)
    expect(count().hidden).toBe(false)
    expect(count().textContent).toBe("5")
    expect(label()).toBe("What is new, 5 unseen")
    expect(element("[data-bell-target=empty]").hidden).toBe(true)
    expect(readAll().hidden).toBe(false)
  })

  it("clears only the reaction line followed", async () => {
    const { calls } = await mountBell()
    const [first, second] = reactions()
    follow(first)
    await settled()

    expect(first.hidden).toBe(true)
    expect(second.hidden).toBe(false)
    expect(count().textContent).toBe("4")
    expect(await sentKeys(calls)).toEqual(["reaction:0"])
  })

  it("keeps a line read here hidden when the frame brings it again", async () => {
    const { calls, frame } = await mountBell()
    follow(reactions()[0])
    frame.replaceChildren(...serverTemplate(linesHtml).content.firstElementChild!.children)
    await settled()

    const again = lines().filter((line) => line.dataset.bellKey?.startsWith("reaction:"))
    again.forEach((line, index) => (line.dataset.bellKey = `reaction:${index}`))
    document.dispatchEvent(new Event("turbo:load"))

    expect(again.map((line) => line.hidden)).toEqual([true, false])
    expect(await sentKeys(calls)).toEqual(["reaction:0"])
  })

  it("clears the lines leading to the page shown, never the lasting daily line", async () => {
    const { calls } = await mountBell("/en/friends")
    expect(shown()).toHaveLength(4)
    expect(element('[data-bell-path="/en/friends"]').hidden).toBe(true)
    expect(count().textContent).toBe("4")

    window.history.pushState({}, "", "/en/booster")
    document.dispatchEvent(new Event("turbo:load"))
    expect(element("#bell-daily").hidden).toBe(false)
    expect(count().textContent).toBe("4")
    expect(await sentKeys(calls)).toEqual(["invitation:TOKEN"])
  })

  it("marks every line but the lasting one read, and drops the button", async () => {
    const { calls } = await mountBell()
    readAll().click()
    await settled()

    expect(shown().map((line) => line.id)).toEqual(["bell-daily"])
    expect(count().textContent).toBe("1")
    expect(readAll().hidden).toBe(true)
    expect(await sentKeys(calls)).toHaveLength(4)
  })

  it("says nothing is new once the last line leaves, as the collected capsule's does", async () => {
    await mountBell()
    readAll().click()
    element("#bell-daily").remove()
    await settled()

    expect(count().hidden).toBe(true)
    expect(label()).toBe("What is new, all seen")
    expect(element("[data-bell-target=empty]").hidden).toBe(false)
  })

  it("reloads its lines on every signal of something new", async () => {
    const { frame } = await mountBell()
    for (const name of [
      "gameble:trades-updated",
      "gameble:friends-updated",
      "gameble:conversations-updated",
      "gameble:reactions-updated",
      "gameble:market-updated",
      "gameble:duels-updated",
    ] as const)
      dispatchGameble(name, {})
    dispatchGameble("gameble:screen-shown", null)

    expect(frame.reload).toHaveBeenCalledTimes(7)
  })
})
