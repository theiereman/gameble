import type { Application } from "@hotwired/stimulus"
import { rememberFocus } from "./duel_lanes_focus"
import type { CardDrag } from "./duel_lanes_drag"
import type { Staging } from "./duel_lanes_stage_runner"

type StreamDetail = { newStream: Element; render: (stream: Element) => void | Promise<void> }

export const currentBoard = () => document.getElementById("duel-board")

const stale = (incoming: HTMLElement) =>
  Number(incoming.dataset.moveNumber) <= Number(currentBoard()?.dataset.moveNumber)

export function refreshShownBoard(application: Application, identifier: string): void {
  const board = currentBoard()
  const controller = board && application.getControllerForElementAndIdentifier(board, identifier)
  ;(controller as { refresh?: () => void } | null)?.refresh?.()
}

export type ShownBoard = {
  element: HTMLElement
  token: string
  staging: () => Staging | null
  drag: () => CardDrag | null
}

// A pushed board waits for the turn being staged and for a drag of its own turn; an older one is dropped.
export function holdPushedBoard(event: Event, shown: ShownBoard): void {
  const detail = (event as CustomEvent<StreamDetail>).detail
  if (detail.newStream.getAttribute("target") !== "duel-board") return
  const incoming = detail.newStream.querySelector("template")?.content.querySelector<HTMLElement>("#duel-board")
  if (!incoming) return
  if (stale(incoming)) return event.preventDefault()
  const render = detail.render
  detail.render = async (stream) => {
    await shown.staging()?.done
    const drag = shown.drag()
    if (drag && incoming.dataset.turn && incoming.dataset.turn === shown.element.dataset.turn) await drag.done
    else drag?.cancel()
    if (stale(incoming)) return
    rememberFocus(currentBoard(), shown.token)
    await render(stream)
  }
}
