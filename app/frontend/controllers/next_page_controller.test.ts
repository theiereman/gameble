// @vitest-environment happy-dom
import { describe, expect, it, vi } from "vitest"
import pageHtml from "../../../test/frontend_fixtures/wanted_pages.html?raw"
import { TURBO_STREAM } from "../lib/next_page"
import { fakeFetch, type FakeRoute } from "../test/fake_fetch"
import { fakeTurbo } from "../test/fake_turbo"
import { mount } from "../test/mount"
import { intersect } from "../test/polyfills"
import NextPageController from "./next_page_controller"

const STREAM = '<turbo-stream action="append" target="wanted-tiles"></turbo-stream>'
const answered: FakeRoute = { headers: { "Content-Type": `${TURBO_STREAM}; charset=utf-8` }, body: STREAM }
const links = () => document.querySelector<HTMLElement>("#wanted-pages")!
const settled = () => new Promise((resolve) => setTimeout(resolve, 5))

async function mountList(route: FakeRoute = answered) {
  const { calls } = fakeFetch({ "GET /en/market/buyers": route })
  const turbo = fakeTurbo()
  await mount(pageHtml, { "next-page": NextPageController })
  return { calls, render: turbo.renderStreamMessage }
}

describe("a list that appends its next page, on the server markup", () => {
  it("fetches the next page as its links come near, once, and renders the stream", async () => {
    const { calls, render } = await mountList()
    intersect(links(), false)
    expect(calls).toHaveLength(0)

    intersect(links(), true)
    intersect(links(), true)
    await settled()

    expect(calls).toHaveLength(1)
    expect(new URL(calls[0].url).searchParams.get("page")).toBe("2")
    expect(new URL(calls[0].url).searchParams.get("rarity")).toBe("epic")
    expect(calls[0].headers.get("Accept")).toBe(TURBO_STREAM)
    expect(render).toHaveBeenCalledExactlyOnceWith(STREAM)
    intersect(links(), true)
    await settled()
    expect(calls).toHaveLength(1)
  })

  it("holds the page while the focus is in the links, and renders it once the focus leaves", async () => {
    const { render } = await mountList()
    const link = links().querySelector<HTMLAnchorElement>("a[rel=next]")!
    link.focus()
    intersect(links(), true)
    await settled()
    expect(render).not.toHaveBeenCalled()

    link.blur()
    link.dispatchEvent(new FocusEvent("focusout", { bubbles: true }))
    await settled()
    expect(render).toHaveBeenCalledExactlyOnceWith(STREAM)
  })

  it("renders nothing from an answer that is not a stream", async () => {
    const { render } = await mountList({ headers: { "Content-Type": "text/html" }, body: "<p></p>" })
    intersect(links(), true)
    await settled()
    expect(render).not.toHaveBeenCalled()
  })

  it("fetches nothing while the page shown is a cached preview", async () => {
    const { calls } = await mountList()
    document.documentElement.setAttribute("data-turbo-preview", "")
    intersect(links(), true)
    await settled()
    document.documentElement.removeAttribute("data-turbo-preview")
    expect(calls).toHaveLength(0)
  })

  it("drops the answer for links a reload replaced meanwhile", async () => {
    const { render } = await mountList()
    const replaced = links()
    intersect(replaced, true)
    replaced.remove()
    await settled()
    expect(render).not.toHaveBeenCalled()
  })

  it("renders no stream into links gone before Turbo gets to it", async () => {
    const { render } = await mountList()
    const rendered = vi.fn()
    render.mockImplementation(() => {
      const event = new CustomEvent("turbo:before-stream-render", { detail: { render: rendered } })
      document.dispatchEvent(event)
      links().remove()
      return event.detail.render({})
    })
    intersect(links(), true)
    await settled()
    expect(render).toHaveBeenCalled()
    expect(rendered).not.toHaveBeenCalled()
  })
})
