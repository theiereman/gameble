type StreamRender = (stream: Element) => Promise<void>

// The board arrives up to three times a turn (the answer to the post, then the broadcasts). Replacing it would
// rebuild every card and redraw its art for a few frames; it is morphed in instead, once any playback has ended.
export class BoardStreams {
  private queue: Promise<void> = Promise.resolve()
  private said: string

  constructor(
    private readonly root: HTMLElement,
    private readonly playing: () => Promise<void> | undefined,
    private readonly morph: (next: Element) => void,
  ) {
    this.said = resultOf(root)
  }

  readonly receive = (event: Event): void => {
    const stream = event.target as Element
    const detail = (event as CustomEvent<{ render: StreamRender }>).detail
    if (stream.getAttribute("target") !== this.root.id || stream.getAttribute("action") !== "replace") return
    if (!detail?.render) return
    const render = detail.render
    detail.render = (streamed) => {
      const turn = this.queue.then(() => this.take(streamed, render))
      this.queue = turn.catch(() => {})
      return turn
    }
  }

  private async take(stream: Element, render: StreamRender): Promise<void> {
    await this.playing()
    const next = (stream as Element & { templateContent?: DocumentFragment }).templateContent?.firstElementChild
    if (next?.id !== this.root.id || !this.root.isConnected) return render(stream)
    const said = resultOf(next)
    // Morphing the same result again would wipe the styles its opening animation is painting.
    if (said && said === this.said) return
    this.said = said
    this.morph(next)
  }
}

function resultOf(board: Element): string {
  const result = board.querySelector<HTMLElement>(".arena-result")
  return result ? `${result.dataset.outcome} ${result.textContent!.replace(/\s+/g, " ").trim()}` : ""
}
