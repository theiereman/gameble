import { getItem, removeItem, setItem, type KeyValueStorage } from "./storage"

export const END_TURN_SILENCED_KEY = "gameble:duel-end-turn-silenced"

export function endTurnIsAsked(storage?: KeyValueStorage | null): boolean {
  return getItem(END_TURN_SILENCED_KEY, storage) === null
}

export function askEndTurn(asked: boolean, storage?: KeyValueStorage | null): void {
  if (asked) removeItem(END_TURN_SILENCED_KEY, storage)
  else setItem(END_TURN_SILENCED_KEY, "1", storage)
}
