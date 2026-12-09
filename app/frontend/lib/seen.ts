export type SendSeen = {
  url: string
  csrfToken: string | null
  fetch?: typeof globalThis.fetch
}

export async function sendSeen({ url, csrfToken, fetch: send = globalThis.fetch }: SendSeen): Promise<boolean> {
  const headers: Record<string, string> = { Accept: "application/json" }
  if (csrfToken) headers["X-CSRF-Token"] = csrfToken
  try {
    const response = await send(url, { method: "POST", headers, credentials: "same-origin", keepalive: true })
    return response.ok
  } catch {
    return false
  }
}
