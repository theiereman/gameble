// @vitest-environment happy-dom
import { afterEach, describe, expect, it, vi } from "vitest"
import { csrfToken, postForm, postJson } from "./request"

function pageToken(token: string | null): void {
  document.head.replaceChildren()
  if (token === null) return
  const meta = document.createElement("meta")
  meta.name = "csrf-token"
  meta.content = token
  document.head.append(meta)
}

const answer = (): Promise<Response> => Promise.resolve(new Response("{}"))

afterEach(() => pageToken(null))

describe("csrfToken", () => {
  it("reads the page's token", () => {
    pageToken("abc")
    expect(csrfToken()).toBe("abc")
  })

  it("is null without a token", () => {
    expect(csrfToken()).toBeNull()
    pageToken("")
    expect(csrfToken()).toBeNull()
  })
})

describe("postJson", () => {
  it("posts a JSON body with the page's token", async () => {
    pageToken("abc")
    const fetch = vi.fn(answer)
    await postJson("/x", { a: 1 }, { fetch })
    expect(fetch).toHaveBeenCalledWith("/x", {
      method: "POST",
      headers: { "Content-Type": "application/json", Accept: "application/json", "X-CSRF-Token": "abc" },
      body: '{"a":1}',
      credentials: "same-origin",
    })
  })

  it("posts without a body or a content type", async () => {
    const fetch = vi.fn(answer)
    await postJson("/x", undefined, { fetch })
    expect(fetch).toHaveBeenCalledWith("/x", {
      method: "POST",
      headers: { Accept: "application/json" },
      credentials: "same-origin",
    })
  })

  it("prefers a given token, even an absent one, and passes the other options", async () => {
    pageToken("abc")
    const fetch = vi.fn(answer)
    const signal = new AbortController().signal
    await postJson(
      "/x",
      { a: 1 },
      { token: null, method: "PATCH", keepalive: true, signal, headers: { K: "v" }, fetch },
    )
    expect(fetch).toHaveBeenCalledWith("/x", {
      method: "PATCH",
      headers: { "Content-Type": "application/json", Accept: "application/json", K: "v" },
      body: '{"a":1}',
      credentials: "same-origin",
      keepalive: true,
      signal,
    })
  })
})

describe("postForm", () => {
  it("posts form fields with only the token header", async () => {
    pageToken("abc")
    const fetch = vi.fn(answer)
    const params = new URLSearchParams({ a: "1" })
    await postForm("/x", params, { fetch })
    expect(fetch).toHaveBeenCalledWith("/x", {
      method: "POST",
      headers: { "X-CSRF-Token": "abc" },
      body: params,
      credentials: "same-origin",
    })
  })
})
