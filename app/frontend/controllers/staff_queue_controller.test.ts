// @vitest-environment happy-dom
import { describe, expect, it, vi } from "vitest"
import panelHtml from "../../../test/frontend_fixtures/staff_queue.html?raw"
import itemsHtml from "../../../test/frontend_fixtures/staff_queue_items.html?raw"
import { dispatchGameble } from "../lib/events"
import { serverTemplate } from "../lib/server_html"
import { mount } from "../test/mount"
import StaffQueueController from "./staff_queue_controller"

const element = <T extends HTMLElement = HTMLElement>(selector: string) => document.querySelector<T>(selector)!
const settled = () => new Promise((resolve) => setTimeout(resolve, 5))

async function mountPanel() {
  await mount(panelHtml, { "staff-queue": StaffQueueController })
  const frame = element("turbo-frame#staff-queue-items") as HTMLElement & { reload: () => void }
  frame.reload = vi.fn()
  return frame
}

describe("staff queue controller", () => {
  it("reloads the list when the server says the queue changed", async () => {
    const frame = await mountPanel()

    dispatchGameble("gameble:staff-queue-updated", {})

    expect(frame.reload).toHaveBeenCalledTimes(1)
  })

  it("gives the list its address when a decision's answer swapped in one without", async () => {
    const frame = await mountPanel()
    frame.removeAttribute("src")

    dispatchGameble("gameble:staff-queue-updated", {})

    expect(frame.getAttribute("src")).toBe("/en/staff-queue")
    expect(frame.reload).not.toHaveBeenCalled()
  })

  it("puts the focus on the next row's first action once a decided row's list is replaced", async () => {
    const frame = await mountPanel()
    const list = serverTemplate(itemsHtml).content.firstElementChild!
    frame.replaceChildren(...list.children)
    await settled()
    const rows = [...document.querySelectorAll<HTMLElement>("li.staff-queue__row")]
    expect(rows.length).toBeGreaterThan(1)

    rows[0].querySelector("form")!.dispatchEvent(new Event("turbo:submit-start", { bubbles: true }))
    const replacement = frame.cloneNode(false) as HTMLElement
    replacement.append(...[...frame.querySelectorAll("li")].slice(1).map((row) => row.cloneNode(true)))
    frame.replaceWith(replacement)
    await settled()

    expect(document.activeElement).toBe(replacement.querySelector("li")!.querySelector("button, a[href]"))
  })

  it("puts the focus on the panel's title when the last row was decided", async () => {
    const frame = await mountPanel()
    frame.replaceChildren(...serverTemplate(itemsHtml).content.firstElementChild!.children)
    await settled()

    element("li.staff-queue__row form, li.staff-queue__row").dispatchEvent(
      new Event("turbo:submit-start", { bubbles: true }),
    )
    const replacement = frame.cloneNode(false) as HTMLElement
    frame.replaceWith(replacement)
    await settled()

    expect(document.activeElement).toBe(element("#staff-queue-title"))
  })

  it("forgets the decided row when the submit ends without the list being replaced", async () => {
    vi.useFakeTimers()
    try {
      const frame = await mountPanel()
      frame.replaceChildren(...serverTemplate(itemsHtml).content.firstElementChild!.children)
      await vi.advanceTimersByTimeAsync(10)
      const form = element("li.staff-queue__row form")
      form.dispatchEvent(new Event("turbo:submit-start", { bubbles: true }))
      form.dispatchEvent(new Event("turbo:submit-end", { bubbles: true }))
      await vi.advanceTimersByTimeAsync(1500)

      const replacement = frame.cloneNode(true) as HTMLElement
      frame.replaceWith(replacement)
      await vi.advanceTimersByTimeAsync(10)

      expect(document.activeElement).not.toBe(replacement.querySelector("button"))
    } finally {
      vi.useRealTimers()
    }
  })
})
