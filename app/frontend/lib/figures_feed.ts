export const FIGURES_DELAY = 200

export type FiguresRequest = (url: string, signal: AbortSignal) => Promise<Response>

const getJson: FiguresRequest = (url, signal) =>
  fetch(url, { headers: { Accept: "application/json" }, credentials: "same-origin", signal })

// Reads the figures the server works out for what the player typed; the last ones stay shown while a newer request is out,
// and an answer that is no longer the latest is dropped.
export class FiguresFeed<Figures> {
  private timer?: ReturnType<typeof setTimeout>
  private pending?: AbortController

  constructor(
    private readonly base: string,
    private readonly arrived: (figures: Figures) => void,
    private readonly request: FiguresRequest = getJson,
    private readonly delay = FIGURES_DELAY,
  ) {}

  ask(params: URLSearchParams, now = false): void {
    this.stop()
    const url = `${this.base}?${params.toString()}`
    if (now) void this.fetch(url)
    else this.timer = setTimeout(() => void this.fetch(url), this.delay)
  }

  stop(): void {
    clearTimeout(this.timer)
    this.pending?.abort()
    this.pending = undefined
  }

  private async fetch(url: string): Promise<void> {
    const pending = new AbortController()
    this.pending = pending
    try {
      const response = await this.request(url, pending.signal)
      if (!response.ok) return
      const figures = (await response.json()) as Figures
      if (this.pending === pending) this.arrived(figures)
    } catch {
      // The last figures stay shown when the answer does not come.
    }
  }
}
