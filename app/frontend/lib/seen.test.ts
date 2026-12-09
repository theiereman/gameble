import { describe, expect, it, vi } from "vitest"
import { sendSeen } from "./seen"

describe("sendSeen", () => {
  it("posts to the url with the CSRF token and the session cookie", async () => {
    const fetch = vi.fn().mockResolvedValue({ ok: true })

    expect(await sendSeen({ url: "/en/welcome/seen", csrfToken: "tok", fetch })).toBe(true)

    expect(fetch).toHaveBeenCalledWith("/en/welcome/seen", {
      method: "POST",
      headers: { Accept: "application/json", "X-CSRF-Token": "tok" },
      credentials: "same-origin",
      keepalive: true,
    })
  })

  it("sends no token header when the page has none", async () => {
    const fetch = vi.fn().mockResolvedValue({ ok: true })

    await sendSeen({ url: "/x", csrfToken: null, fetch })

    expect(fetch.mock.calls[0][1].headers).toEqual({ Accept: "application/json" })
  })

  it("answers false on a refusal or a network failure", async () => {
    expect(await sendSeen({ url: "/x", csrfToken: null, fetch: vi.fn().mockResolvedValue({ ok: false }) })).toBe(false)
    expect(await sendSeen({ url: "/x", csrfToken: null, fetch: vi.fn().mockRejectedValue(new Error("offline")) })).toBe(
      false,
    )
  })
})
