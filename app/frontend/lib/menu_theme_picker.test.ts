import { describe, expect, it, vi } from "vitest"
import { DEFAULT_THEME, sendChoice, tileKey } from "./menu_theme_picker"

describe("tileKey", () => {
  it("names a theme's tile by its key and the default theme's by its own", () => {
    expect(tileKey("rpg")).toBe("rpg")
    expect(tileKey(null)).toBe(DEFAULT_THEME)
    expect(tileKey("")).toBe(DEFAULT_THEME)
  })
})

describe("sendChoice", () => {
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } })

  it("patches the theme as JSON with the CSRF token and reads the theme and its announcement", async () => {
    const fetch = vi.fn().mockResolvedValue(json({ theme: "rpg", announcement: "Applied." }))

    const result = await sendChoice({ url: "/en/personalization/theme", theme: "rpg", csrfToken: "t", fetch })

    expect(result).toEqual({ kind: "chosen", theme: "rpg", announcement: "Applied." })
    const [url, init] = fetch.mock.calls[0]
    expect(url).toBe("/en/personalization/theme")
    expect(init.method).toBe("PATCH")
    expect(init.headers).toMatchObject({ "X-CSRF-Token": "t", Accept: "application/json" })
    expect(JSON.parse(init.body)).toEqual({ theme: "rpg" })
  })

  it("sends an empty theme for the default one and reads none back", async () => {
    const fetch = vi.fn().mockResolvedValue(json({ theme: null, announcement: "Removed." }))

    const result = await sendChoice({ url: "/t", theme: "", csrfToken: null, fetch })

    expect(JSON.parse(fetch.mock.calls[0][1].body)).toEqual({ theme: "" })
    expect(fetch.mock.calls[0][1].headers).not.toHaveProperty("X-CSRF-Token")
    expect(result).toEqual({ kind: "chosen", theme: null, announcement: "Removed." })
  })

  it("reads the server's message from a refusal", async () => {
    const fetch = vi.fn().mockResolvedValue(json({ error: { code: "theme_locked", message: "Still locked." } }, 422))

    expect(await sendChoice({ url: "/t", theme: "rpg", csrfToken: null, fetch })).toEqual({
      kind: "refused",
      message: "Still locked.",
    })
  })

  it("fails on a refusal without a message, a broken answer or a network error", async () => {
    const wordless = vi.fn().mockResolvedValue(json({ error: {} }, 422))
    const page = vi.fn().mockResolvedValue(new Response("<html></html>", { status: 200 }))
    const themeless = vi.fn().mockResolvedValue(json({ announcement: "Applied." }))
    const silent = vi.fn().mockResolvedValue(json({ theme: "rpg" }))
    const offline = vi.fn().mockRejectedValue(new TypeError("offline"))

    for (const fetch of [wordless, page, themeless, silent, offline]) {
      expect(await sendChoice({ url: "/t", theme: "rpg", csrfToken: null, fetch })).toEqual({ kind: "failed" })
    }
  })
})
