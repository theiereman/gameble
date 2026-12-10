import type { RevealMode } from "./booster_types"
import { NO_TIMINGS, type OpeningTimings } from "./opening_timings"
import { postJson } from "./request"

export type SendReveal = {
  url: string
  mode: RevealMode
  timings?: OpeningTimings
  csrfToken: string | null
  fetch?: typeof globalThis.fetch
}

export async function sendReveal({
  url,
  mode,
  timings = NO_TIMINGS,
  csrfToken,
  fetch: send = globalThis.fetch,
}: SendReveal): Promise<void> {
  try {
    await postJson(url, { mode, ...timings }, { token: csrfToken, keepalive: true, fetch: send })
  } catch {
    return
  }
}
