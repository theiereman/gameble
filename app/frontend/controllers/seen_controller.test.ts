// @vitest-environment happy-dom
import { Application } from "@hotwired/stimulus"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { serverTemplate } from "../lib/server_html"
import SeenController from "./seen_controller"

describe("seen controller", () => {
  let application: Application
  const fetch = vi.fn().mockResolvedValue({ ok: true })

  beforeEach(() => {
    vi.stubGlobal("fetch", fetch)
    fetch.mockClear()
    document.head.replaceChildren(serverTemplate('<meta name="csrf-token" content="tok">').content)
    application = Application.start()
    application.register("seen", SeenController)
  })

  afterEach(() => {
    application.stop()
    vi.unstubAllGlobals()
  })

  it("posts once to its url as soon as it connects, with the page's CSRF token", async () => {
    document.body.replaceChildren(
      serverTemplate('<dialog data-controller="seen" data-seen-url-value="/en/welcome/seen"></dialog>').content,
    )
    await Promise.resolve()

    expect(fetch).toHaveBeenCalledTimes(1)
    const [url, init] = fetch.mock.calls[0]
    expect(url).toBe("/en/welcome/seen")
    expect(init.method).toBe("POST")
    expect(init.headers["X-CSRF-Token"]).toBe("tok")
  })
})
