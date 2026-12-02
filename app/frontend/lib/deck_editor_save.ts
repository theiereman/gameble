export type SaveResult =
  { kind: "saved"; body: Record<string, unknown> } | { kind: "refused"; message: string } | { kind: "failed" }

type Send = { url: string; method: "PATCH"; body: Record<string, string | number>; csrfToken: string | null }

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === "object" && value !== null && !Array.isArray(value)

export async function sendChange({ url, method, body, csrfToken }: Send): Promise<SaveResult> {
  const headers: Record<string, string> = { "Content-Type": "application/json", Accept: "application/json" }
  if (csrfToken) headers["X-CSRF-Token"] = csrfToken

  let json: unknown = null
  let response: Response
  try {
    response = await fetch(url, { method, headers, body: JSON.stringify(body), credentials: "same-origin" })
    json = await response.json()
  } catch {
    return { kind: "failed" }
  }
  if (response.ok) return { kind: "saved", body: isRecord(json) ? json : {} }
  if (response.status !== 422 || !isRecord(json) || !isRecord(json.error)) return { kind: "failed" }
  const { message } = json.error
  return typeof message === "string" ? { kind: "refused", message } : { kind: "failed" }
}
