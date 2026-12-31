// @vitest-environment happy-dom
import { describe, expect, it, vi } from "vitest"
import { serverTemplate } from "./server_html"
import { BoardStreams } from "./duel_arena_stream"

const board = (result = "") => serverTemplate(`<div id="duel-board">${result}</div>`)
const finished = () => board('<section class="arena-result" data-outcome="won">Won</section>')

const arrive = (streams: BoardStreams, markup: HTMLTemplateElement) => {
  const stream = document.createElement("turbo-stream-probe")
  stream.setAttribute("target", "duel-board")
  stream.setAttribute("action", "replace")
  Object.assign(stream, { templateContent: markup.content })
  const detail = { render: vi.fn(async (_: Element) => {}) as (stream: Element) => Promise<void> }
  stream.addEventListener("turbo:before-stream-render", streams.receive)
  stream.dispatchEvent(new CustomEvent("turbo:before-stream-render", { detail }))
  return detail.render(stream)
}

const onPage = () => {
  document.body.replaceChildren(board().content)
  return document.getElementById("duel-board")!
}

describe("the boards arriving during a season duel", () => {
  it("renders them one after the other, each once what is playing by then has ended", async () => {
    let playing: Promise<void> | undefined
    let end = () => {}
    const morph = vi.fn(() => {
      playing = new Promise<void>((resolve) => (end = resolve))
    })
    const streams = new BoardStreams(onPage(), async () => playing, morph)

    const first = arrive(streams, board())
    const second = arrive(streams, board())
    await first
    await new Promise((resolve) => setTimeout(resolve))
    expect(morph).toHaveBeenCalledOnce()

    end()
    await second
    expect(morph).toHaveBeenCalledTimes(2)
  })

  it("leaves a result alone when the board arriving says nothing new", async () => {
    const morph = vi.fn()
    const streams = new BoardStreams(onPage(), async () => undefined, morph)

    await arrive(streams, finished())
    await arrive(streams, finished())

    expect(morph).toHaveBeenCalledOnce()
  })
})
