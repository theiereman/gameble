export const DEFAULT_THEME = "default"

export function tileKey(theme: string | null): string {
  return theme || DEFAULT_THEME
}

export type ChoiceResult =
  | { kind: "chosen"; theme: string | null; announcement: string }
  | { kind: "refused"; message: string }
  | { kind: "failed" }

export type SendChoice = {
  url: string
  theme: string
  csrfToken: string | null
  fetch?: typeof globalThis.fetch
}

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === "object" && value !== null && !Array.isArray(value)

function refusal(body: Record<string, unknown>): ChoiceResult {
  const message = isRecord(body.error) ? body.error.message : null
  return typeof message === "string" && message !== "" ? { kind: "refused", message } : { kind: "failed" }
}

function choice(body: Record<string, unknown>): ChoiceResult {
  const { theme, announcement } = body
  if (typeof announcement !== "string") return { kind: "failed" }
  if (theme === null) return { kind: "chosen", theme: null, announcement }
  return typeof theme === "string" && theme !== "" ? { kind: "chosen", theme, announcement } : { kind: "failed" }
}

export async function sendChoice({
  url,
  theme,
  csrfToken,
  fetch: send = globalThis.fetch,
}: SendChoice): Promise<ChoiceResult> {
  const headers: Record<string, string> = { "Content-Type": "application/json", Accept: "application/json" }
  if (csrfToken) headers["X-CSRF-Token"] = csrfToken

  try {
    const response = await send(url, {
      method: "PATCH",
      headers,
      body: JSON.stringify({ theme }),
      credentials: "same-origin",
    })
    const body: unknown = await response.json()
    if (!isRecord(body)) return { kind: "failed" }
    return response.ok ? choice(body) : refusal(body)
  } catch {
    return { kind: "failed" }
  }
}
