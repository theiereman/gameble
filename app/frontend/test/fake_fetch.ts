import { vi } from "vitest"

export type FakeResponse = { status?: number; body?: string; headers?: Record<string, string> }
export type FakeRoute = FakeResponse | ((request: Request) => FakeResponse | Promise<FakeResponse>)
export type FakeRoutes = Record<string, FakeRoute>

export function installCsrfMeta(token = "test-csrf-token") {
  document.head.querySelector('meta[name="csrf-token"]')?.remove()
  const meta = document.createElement("meta")
  meta.name = "csrf-token"
  meta.content = token
  document.head.append(meta)
}

// Routes are keyed "METHOD /path"; a request with no route fails the test loudly.
export function fakeFetch(routes: FakeRoutes) {
  installCsrfMeta()
  const calls: Request[] = []
  const stub = vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
    const request = new Request(
      new URL(input instanceof Request ? input.url : String(input), window.location.href),
      init,
    )
    calls.push(request)
    const key = `${request.method} ${new URL(request.url).pathname}`
    const route = routes[key]
    if (!route) throw new Error(`fakeFetch: no route for ${key}`)
    const { status = 200, body = "", headers = {} } = typeof route === "function" ? await route(request) : route
    return new Response(body, { status, headers })
  })
  vi.stubGlobal("fetch", stub)
  return { calls, fetch: stub }
}
