import { focusStop } from "./duel_lanes_board"

let focusAcrossBoards: { token: string; key: string } | null = null

export function rememberFocus(board: HTMLElement | null, token: string): void {
  const focused = document.activeElement as HTMLElement | null
  if (!focused || !board?.contains(focused)) return
  focusAcrossBoards = { token, key: focused.closest<HTMLElement>("[data-focus-key]")?.dataset.focusKey ?? "" }
}

export function restoreFocus(board: HTMLElement, token: string, shown: HTMLElement[]): void {
  if (focusAcrossBoards?.token !== token) return
  const key = focusAcrossBoards.key
  focusAcrossBoards = null
  const laid = key.startsWith("laid:") ? `, [data-focus-key="${key.replace("laid:", "committed:")}"]` : ""
  focusFirst(board, `[data-focus-key="${key}"]${laid}`, shown)
}

// The next turn has opened: RÉVÉLER hands over to the first card, and a focus lost with the staged cards comes back.
export function settleFocus(reveal: HTMLElement | null, shown: HTMLElement[]): void {
  const active = document.activeElement
  if (active === document.body || (reveal && active === reveal)) focusStop(shown[0], shown)
}

const arrived = new Set<string>()

// A duel just opened gives its heading, which names the opponent; a pushed board of it never takes the focus back.
export function focusArrival(board: HTMLElement, token: string): void {
  const seen = arrived.has(token)
  arrived.add(token)
  if (seen || document.activeElement !== document.body) return
  board.querySelector<HTMLElement>("#duel-heading")?.focus({ preventScroll: true })
}

// The card wherever it stands on the board now, which after a pushed board may be another place than where it was.
export function focusCard(board: HTMLElement, cardKey: string, shown: HTMLElement[]): void {
  focusFirst(board, `[data-card-key="${cardKey}"]`, shown)
}

function focusFirst(board: HTMLElement, selector: string, shown: HTMLElement[]): void {
  const kept = Array.from(board.querySelectorAll<HTMLElement>(selector)).find(
    (element) => !element.hidden && !element.closest("[hidden]"),
  )
  const fallback =
    kept ??
    shown[0] ??
    board.querySelector<HTMLElement>("[data-focus-key='reveal']") ??
    board.querySelector<HTMLElement>("#duel-heading")
  fallback?.focus()
}
