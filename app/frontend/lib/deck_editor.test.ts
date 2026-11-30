import { describe, expect, it } from "vitest"
import {
  activateFirst,
  choose,
  chooseGap,
  collectionView,
  countOf,
  failed,
  focusAfterRemoval,
  loaded,
  move,
  nextToSend,
  noticeText,
  refused,
  removeSlot,
  rename,
  requestFor,
  saved,
  slotsView,
  start,
  type DeckState,
  type DeckStrings,
  type Entry,
} from "./deck_editor"

const STRINGS: DeckStrings = {
  add: "Add",
  added: "%{card} added, %{count} of 12",
  countHidden: "%{count} of 12",
  deleteTitle: 'Delete the deck "%{deck}"?',
  full: "The deck is full.",
  inDeck: "In the deck",
  inDeckSuffix: ", in the deck",
  removeSlot: "Remove %{card} from the deck",
  removed: "%{card} removed, %{count} of 12",
  sameGame: "This game is already in the deck.",
  saveFailed: "Could not save, try again.",
  saveStateFailed: "Not saved",
  saveStateSaved: "Saved",
  saveStateSaving: "Saving…",
  notYetRanked: "This card gets its stats on Monday.",
  noFreeCopy: "All your copies of this card are reserved.",
  sorted: "Collection sorted: %{call}",
  calls: { "release-low": "Oldest", "popularity-high": "Most popular" },
}

const entry = (ref: string, overrides: Partial<Entry> = {}): Entry => ({
  ref,
  game: ref.split(":")[0] ?? ref,
  title: ref.split(":")[0] ?? ref,
  availability: "available",
  movesText: "",
  movesSentence: "",
  ...overrides,
})

const games = Array.from({ length: 14 }, (_, index) => entry(`game-${index}:1`))
const order = games.map((game) => game.ref)

function fresh(entries: Entry[] = games): DeckState {
  return start({ token: null, url: null, name: "", slots: [], entries })
}

function saved_deck(slots: (string | null)[] = []): DeckState {
  return start({ token: "T".repeat(24), url: "/en/duels/decks/T", name: "Vieux", slots, entries: games })
}

describe("choose", () => {
  it("puts a card in the first empty slot and, on a new deck, creates the deck first", () => {
    const state = choose(fresh(), "game-0:1")

    expect(state.slots[0]).toBe("game-0:1")
    expect(countOf(state)).toBe(1)
    expect(state.pending).toEqual([
      { kind: "create", name: null },
      { kind: "add", ref: "game-0:1", slot: 1 },
    ])
    expect(noticeText(state, STRINGS)).toBe("game-0 added, 1 of 12")
  })

  it("takes out a card already in the deck, leaving its slot empty", () => {
    const state = choose(choose(choose(saved_deck(), "game-0:1"), "game-1:1"), "game-0:1")

    expect(state.slots.slice(0, 2)).toEqual([null, "game-1:1"])
    expect(state.pending.at(-1)).toEqual({ kind: "remove", ref: "game-0:1", slot: 1 })
    expect(noticeText(state, STRINGS)).toBe("game-0 removed, 1 of 12")
    expect(choose(state, "game-2:1").slots[0]).toBe("game-2:1")
  })

  it("refuses another edition of a game in the deck, before sending anything", () => {
    const entries = [entry("portal:1", { game: "portal" }), entry("portal:2", { game: "portal" })]
    const state = choose(choose(fresh(entries), "portal:1"), "portal:2")

    expect(state.slots.filter(Boolean)).toEqual(["portal:1"])
    expect(state.pending).toHaveLength(2)
    expect(noticeText(state, STRINGS)).toBe("This game is already in the deck.")
  })

  it("knows the game of a deck card on no loaded page from its slot", () => {
    const slotted = start({
      token: "T".repeat(24),
      url: "/en/duels/decks/T",
      name: "Vieux",
      slots: ["portal:1"],
      entries: [entry("portal:1", { game: "portal" })],
    })
    const state = choose(loaded(slotted, [entry("portal:2", { game: "portal" })], ["portal:2"]), "portal:2")

    expect(state.slots.filter(Boolean)).toEqual(["portal:1"])
    expect(noticeText(state, STRINGS)).toBe("This game is already in the deck.")
  })

  it("refuses a thirteenth card", () => {
    const full = games.slice(0, 12).reduce((state, game) => choose(state, game.ref), saved_deck())
    const state = choose(full, "game-12:1")

    expect(countOf(state)).toBe(12)
    expect(state.pending).toHaveLength(12)
    expect(noticeText(state, STRINGS)).toBe("The deck is full.")
  })

  it("refuses an edition with no stats or no free copy, saying why", () => {
    const entries = [entry("a:1", { availability: "unranked" }), entry("b:1", { availability: "reserved" })]

    expect(noticeText(choose(fresh(entries), "a:1"), STRINGS)).toBe("This card gets its stats on Monday.")
    expect(noticeText(choose(fresh(entries), "b:1"), STRINGS)).toBe("All your copies of this card are reserved.")
    expect(choose(fresh(entries), "b:1").pending).toEqual([])
  })

  it("makes the chosen card the collection's tab stop", () => {
    const state = choose(saved_deck(), "game-3:1")

    expect(collectionView(state)).toEqual({ inDeck: new Set(["game-3:1"]), active: "game-3:1" })
  })
})

describe("saving", () => {
  it("sends the changes one at a time in order, the deck's creation first", () => {
    let state = choose(choose(fresh(), "game-0:1"), "game-1:1")

    expect(requestFor(state, nextToSend(state)!, "/en/duels/decks")).toEqual({
      url: "/en/duels/decks",
      method: "POST",
      body: { name: null },
    })
    state = saved(state, { token: "T".repeat(24), url: "/en/duels/decks/T", name: "Deck 1" })
    expect([state.token, state.name, state.savedName]).toEqual(["T".repeat(24), "Deck 1", "Deck 1"])
    expect(requestFor(state, nextToSend(state)!, "/en/duels/decks")).toEqual({
      url: "/en/duels/decks/T/cards",
      method: "POST",
      body: { ref: "game-0:1" },
    })
    state = saved(saved(state, {}), {})
    expect(nextToSend(state)).toBeNull()
  })

  it("keeps a failed change on screen and resends it before the next change", () => {
    let state = choose(saved_deck(), "game-0:1")
    state = failed(state)

    expect(state.slots[0]).toBe("game-0:1")
    expect(noticeText(state, STRINGS)).toBe("Could not save, try again.")

    state = choose(state, "game-1:1")
    expect(nextToSend(state)).toEqual({ kind: "add", ref: "game-0:1", slot: 1 })
    state = saved(state, {})
    expect(nextToSend(state)).toEqual({ kind: "add", ref: "game-1:1", slot: 2 })
  })

  it("takes back a refused card and says why", () => {
    const state = refused(
      choose(saved_deck(), "game-0:1"),
      "no_free_copy",
      "All your copies of this card are reserved.",
    )

    expect(state.slots[0]).toBeNull()
    expect(state.pending).toEqual([])
    expect(noticeText(state, STRINGS)).toBe("All your copies of this card are reserved.")
  })

  it("moves a saved card to the slot the server gave it, after an earlier card was refused", () => {
    let state = choose(choose(saved_deck(), "game-0:1"), "game-1:1")
    state = refused(state, "no_free_copy", "All your copies of this card are reserved.")
    state = choose(state, "game-2:1")
    expect(state.slots.slice(0, 2)).toEqual(["game-2:1", "game-1:1"])

    state = saved(state, { slot: 1, count: 1 })

    expect(state.slots.slice(0, 2)).toEqual(["game-1:1", "game-2:1"])
    expect(saved(state, { slot: 2, count: 2 }).slots.slice(0, 2)).toEqual(["game-1:1", "game-2:1"])
  })

  it("puts back a card whose removal was refused", () => {
    const state = refused(removeSlot(saved_deck(["game-0:1"]), 1), "deck_not_found", "This deck cannot be found.")

    expect(state.slots[0]).toBe("game-0:1")
  })

  it("takes out a deck card on no loaded page by its slot, saying its title, and puts it back when refused", () => {
    const slotted = start({
      token: "T".repeat(24),
      url: "/en/duels/decks/T",
      name: "Vieux",
      slots: ["far:3"],
      entries: [entry("far:3", { title: "Far Away" })],
    })
    const removed = removeSlot(loaded(slotted, games, order), 1)

    expect(noticeText(removed, STRINGS)).toBe("Far Away removed, 0 of 12")
    const back = refused(removed, "deck_not_found", "This deck cannot be found.")
    expect(back.slots[0]).toBe("far:3")
    expect(slotsView(back, STRINGS)[0]).toMatchObject({ ref: "far:3", label: "Remove Far Away from the deck" })
  })

  it("names a new deck by its first change when that change is the name, and keeps the saved name on a refusal", () => {
    let state = rename(fresh(), "  Vieux briscards ")
    expect(state.pending).toEqual([{ kind: "create", name: "Vieux briscards" }])

    state = refused(state, "deck_name_taken", "You already have a deck with this name.")
    expect([state.name, state.nameRefusal, state.token]).toEqual(["", "You already have a deck with this name.", null])
  })

  it("renames a saved deck, reverting to the saved name when refused", () => {
    let state = rename(saved_deck(), "")
    expect(requestFor(state, nextToSend(state)!, "/en/duels/decks")).toEqual({
      url: "/en/duels/decks/T",
      method: "PATCH",
      body: { name: "" },
    })
    state = refused(state, "deck_name_required", "Name the deck.")
    expect([state.name, state.nameRefusal]).toEqual(["Vieux", "Name the deck."])
    expect(rename(state, "Vieux").nameRefusal).toBeNull()
    expect(rename(saved_deck(), " Vieux ").pending).toEqual([])
  })

  it("on a refused creation by its name, still creates the deck its cards wait for", () => {
    const state = refused(
      choose(rename(fresh(), "Vieux"), "game-0:1"),
      "deck_name_taken",
      "You already have a deck with this name.",
    )

    expect(state.pending).toEqual([
      { kind: "create", name: null },
      { kind: "add", ref: "game-0:1", slot: 1 },
    ])
    expect(state.slots[0]).toBe("game-0:1")
  })

  it("on a sixth deck, takes back every change waiting for it", () => {
    const state = refused(choose(fresh(), "game-0:1"), "too_many_decks", "Five decks at most.")

    expect(state.slots.every((slot) => slot === null)).toBe(true)
    expect(state.pending).toEqual([])
    expect(noticeText(state, STRINGS)).toBe("Five decks at most.")
  })
})

describe("focus and keys", () => {
  it("after a slot's card is taken out, goes to the next filled slot, else to the collection", () => {
    const state = saved_deck(["game-0:1", null, "game-2:1", "game-3:1"])

    expect(focusAfterRemoval(removeSlot(state, 1), 1)).toBe(3)
    expect(focusAfterRemoval(removeSlot(state, 4), 4)).toBeNull()
    expect(activateFirst(choose(state, "game-5:1"), order).active).toBe("game-0:1")
  })

  it("moves the collection's tab stop with the arrow keys over the loaded cards, in their order", () => {
    const state = loaded(saved_deck(), [], order)

    expect(move(state, order, "ArrowDown", 1).active).toBe("game-1:1")
    expect(move(state, order, "ArrowRight", 2).active).toBe("game-1:1")
    expect(move(state, order, "End", 2).active).toBe("game-13:1")
    expect(move(state, order.slice(0, 3), "End", 2).active).toBe("game-2:1")
    expect(move(state, order, "ArrowUp", 1)).toBe(state)
    expect(move(state, order, "a", 1)).toBe(state)
  })
})

describe("views", () => {
  it("draws a filled slot as its card with a button name taking it out", () => {
    const view = slotsView(saved_deck(["game-0:1"]), STRINGS)

    expect(view[0]).toEqual({
      ref: "game-0:1",
      label: "Remove game-0 from the deck",
      moves: "",
    })
    expect(view.slice(1).every((slot) => slot === null)).toBe(true)
    expect(view).toHaveLength(12)
  })
})

describe("loading the collection", () => {
  it("puts the tab stop on the first loaded card, keeps it while its card stays loaded, and learns each card", () => {
    const first = loaded(fresh([]), games.slice(0, 2), ["game-0:1", "game-1:1"])
    expect(first.active).toBe("game-0:1")
    expect(Object.keys(first.entries)).toEqual(["game-0:1", "game-1:1"])

    const moved = move(first, ["game-0:1", "game-1:1"], "ArrowRight", 2)
    const appended = loaded(moved, games.slice(2, 4), order.slice(0, 4))
    expect(appended.active).toBe("game-1:1")
    expect(appended.entries["game-3:1"]?.title).toBe("game-3")

    expect(loaded(appended, [], ["game-5:1"]).active).toBe("game-5:1")
    expect(loaded(appended, [], order.slice(0, 4))).toBe(appended)
    expect(activateFirst(appended, ["game-9:1", "game-1:1"]).active).toBe("game-9:1")
  })

  it("on a gap, says the collection is sorted by its call", () => {
    expect(noticeText(chooseGap(saved_deck(), "release-low"), STRINGS)).toBe("Collection sorted: Oldest")
  })
})

describe("moves", () => {
  it("draws a deck card's moved stats under it and ends its button's name with each move", () => {
    const moved = entry("game-0:1", {
      movesText: "▲ Pop.",
      movesSentence: "Popularity up: 62, against 55 last Monday",
    })
    const state = start({ token: null, url: null, name: "", slots: ["game-0:1"], entries: [moved] })

    expect(slotsView(state, STRINGS)[0]).toMatchObject({
      moves: "▲ Pop.",
      label: "Remove game-0 from the deck. Popularity up: 62, against 55 last Monday",
    })
  })
})
