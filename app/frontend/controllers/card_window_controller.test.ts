import { beforeEach, describe, expect, it, vi } from "vitest"
import cardWindow from "../../../test/frontend_fixtures/card_window.html?raw"
import { serverTemplate } from "../lib/server_html"
import { mount } from "../test/mount"
import CardWindowArrivalController from "./card_window_arrival_controller"
import CardWindowController from "./card_window_controller"
import DialogController from "./dialog_controller"

const link = `<a href="/en/cards/portal" data-turbo-frame="card-window">Portal</a>`
const dialog = () => document.querySelector<HTMLDialogElement>("#card-window-dialog")!
const frame = () => dialog().querySelector<HTMLElement>("#card-window")!
const opener = () => document.querySelector<HTMLAnchorElement>("a[data-turbo-frame=card-window]")!

function send(name: string, detail: object = {}, target: EventTarget = frame()): CustomEvent {
  const event = new CustomEvent(name, { bubbles: true, cancelable: true, detail })
  target.dispatchEvent(event)
  return event
}

function load(content = "<p>Portal</p>"): void {
  frame().setAttribute("src", "/en/cards/portal")
  send("turbo:before-fetch-request")
  frame().replaceChildren(serverTemplate(content).content)
  send("turbo:frame-load")
}

function openFromLink(): void {
  document.addEventListener("click", (event) => event.preventDefault(), { once: true })
  opener().click()
  load()
}

describe("a card's window over the screen", () => {
  beforeEach(async () => {
    await mount(link + cardWindow, { dialog: DialogController, "card-window": CardWindowController })
  })

  it("opens as its card loads; closed, it empties and gives the focus back to the link", () => {
    openFromLink()
    expect(dialog().open).toBe(true)

    dialog().close()
    expect(frame().childElementCount).toBe(0)
    expect(frame().hasAttribute("src")).toBe(false)
    expect(document.activeElement).toBe(opener())
  })

  it("stays open while its inner frames load, and drops a card that arrives once closed", () => {
    openFromLink()
    dialog().close()

    frame().replaceChildren(serverTemplate("<p>late</p>").content)
    send("turbo:frame-load")
    expect(dialog().open).toBe(false)
    expect(frame().childElementCount).toBe(0)
  })

  it("closes when the page leaves its screen, not when the screen refreshes", () => {
    openFromLink()
    send("turbo:visit", { url: location.href }, document)
    expect(dialog().open).toBe(true)

    send("turbo:visit", { url: `${location.origin}/en/library` }, document)
    expect(dialog().open).toBe(false)
  })

  it("closes on a failed request, and visits an answer that holds no card", () => {
    openFromLink()
    send("turbo:fetch-request-error")
    expect(dialog().open).toBe(false)

    load()
    const visit = vi.fn()
    const response = new Response()
    expect(send("turbo:frame-missing", { response, visit }).defaultPrevented).toBe(true)
    expect(visit).toHaveBeenCalledWith(response)
    expect(dialog().open).toBe(false)
  })
})

describe("landing on the screen of a card's address", () => {
  it("follows the link to the card once, and leaves no link behind", async () => {
    const followed = vi.fn((event: Event) => event.preventDefault())
    document.addEventListener("click", followed, { once: true })

    await mount(link.replace("<a ", `<a hidden data-controller="card-window-arrival" `), {
      "card-window-arrival": CardWindowArrivalController,
    })

    expect(followed).toHaveBeenCalledOnce()
    expect(document.querySelector("a")).toBeNull()
  })
})
