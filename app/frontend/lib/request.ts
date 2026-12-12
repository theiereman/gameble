export type RequestOptions = {
  method?: "POST" | "PATCH"
  token?: string | null
  headers?: Record<string, string>
  keepalive?: boolean
  signal?: AbortSignal
  fetch?: typeof globalThis.fetch
}

export function csrfToken(): string | null {
  return document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content || null
}

function withToken(headers: Record<string, string>, options: RequestOptions): Record<string, string> {
  const token = options.token === undefined ? csrfToken() : options.token
  return token ? { ...headers, "X-CSRF-Token": token } : headers
}

function init(headers: Record<string, string>, body: string | URLSearchParams | undefined, options: RequestOptions) {
  return {
    method: options.method ?? "POST",
    headers: { ...headers, ...options.headers },
    ...(body === undefined ? {} : { body }),
    credentials: "same-origin" as const,
    ...(options.keepalive ? { keepalive: true } : {}),
    ...(options.signal ? { signal: options.signal } : {}),
  }
}

export function postJson(url: string, body?: unknown, options: RequestOptions = {}): Promise<Response> {
  const send = options.fetch ?? globalThis.fetch
  const headers = withToken(
    body === undefined
      ? { Accept: "application/json" }
      : { "Content-Type": "application/json", Accept: "application/json" },
    options,
  )
  return send(url, init(headers, body === undefined ? undefined : JSON.stringify(body), options))
}

export function postForm(url: string, params: URLSearchParams, options: RequestOptions = {}): Promise<Response> {
  const send = options.fetch ?? globalThis.fetch
  return send(url, init(withToken({}, options), params, options))
}
