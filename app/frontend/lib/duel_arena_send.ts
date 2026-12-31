import type { Pick } from "./duel_arena"

type AnswerDetail = { fetchResponse: { succeeded: boolean; redirected: boolean } }

export function fillPicks(cards: HTMLInputElement[], slots: HTMLInputElement[], picks: Pick[]): void {
  cards.forEach((input, order) => fill(input, picks[order]?.index))
  slots.forEach((input, order) => fill(input, picks[order]?.slot))
}

// Turbo would draw an error page over the board and lose the turn being planned.
export function keepBoard(event: Event): void {
  const { succeeded, redirected } = (event as CustomEvent<AnswerDetail>).detail.fetchResponse
  if (!succeeded && !redirected) event.preventDefault()
}

export function sendFailed(event: Event): boolean {
  return !(event as CustomEvent<{ success: boolean }>).detail.success
}

function fill(input: HTMLInputElement, value: number | undefined): void {
  input.value = String(value ?? "")
  input.disabled = value === undefined
}
