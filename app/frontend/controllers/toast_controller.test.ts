// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import toastsHtml from "../../../test/frontend_fixtures/toasts.html?raw"
import { dispatchGameble } from "../lib/events"
import { mount } from "../test/mount"
import ToastController from "./toast_controller"

const toasts = () => [...document.querySelectorAll<HTMLElement>(".toasts > .toast")]
const close = () => document.querySelector<HTMLButtonElement>(".toasts > .toast .toast__close")!
const mountRegion = () => mount(toastsHtml, { toast: ToastController })

describe("the shell's toasts on the server markup", () => {
  it("adds a toast from the server's template on a gameble:toast event, closed by its button", async () => {
    await mountRegion()
    expect(toasts()).toHaveLength(0)

    dispatchGameble("gameble:toast", { title: "Proposition envoyée", message: "Léa a 7 jours pour répondre." })

    const [toast] = toasts()
    expect(toast.classList.contains("toast--notice")).toBe(true)
    expect(toast.querySelector(".toast__title")?.textContent).toBe("Proposition envoyée")
    expect(toast.querySelector(".toast__message")?.textContent).toBe("Léa a 7 jours pour répondre.")
    expect(close().getAttribute("aria-label")).toBe("Close")
    await Promise.resolve()

    close().click()
    expect(toasts()).toHaveLength(0)
  })

  it("closes with Escape while the focus is in it", async () => {
    await mountRegion()
    dispatchGameble("gameble:toast", { message: "Press Esc to close me." })

    close().focus()
    close().dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }))

    expect(toasts()).toHaveLength(0)
  })
})
