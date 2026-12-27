import { writeKeyLabel } from "./key_label"
import {
  dealt,
  figure,
  fill,
  hasRoom,
  laneCardPlaces,
  laneFull,
  litSegments,
  overBudget,
  projectedLead,
  refusal,
  remaining,
  signed,
  spokenSigned,
  type SignWords,
  type Placement,
  type Turn,
} from "./duel_lanes"

export type LaneBoard = {
  side: HTMLElement[]
  lane: HTMLElement[]
  mine: HTMLElement[]
  card: HTMLButtonElement[]
  laid: HTMLTemplateElement[]
  targets: HTMLElement | null
  target: HTMLButtonElement[]
  budget: HTMLElement | null
  reveal: HTMLButtonElement | null
  lead: HTMLElement[]
  trail: HTMLElement[]
  warning: HTMLElement | null
}

export type BoardTargets = {
  sideTargets: HTMLElement[]
  laneTargets: HTMLElement[]
  mineTargets: HTMLElement[]
  cardTargets: HTMLButtonElement[]
  laidTargets: HTMLTemplateElement[]
  targetTargets: HTMLButtonElement[]
  hasTargetsTarget: boolean
  targetsTarget: HTMLElement
  hasBudgetTarget: boolean
  budgetTarget: HTMLElement
  hasRevealTarget: boolean
  revealTarget: HTMLButtonElement
  leadTargets: HTMLElement[]
  trailTargets: HTMLElement[]
  hasWarningTarget: boolean
  warningTarget: HTMLElement
}

export const boardOf = (targets: BoardTargets): LaneBoard => ({
  side: targets.sideTargets,
  lane: targets.laneTargets,
  mine: targets.mineTargets,
  card: targets.cardTargets,
  laid: targets.laidTargets,
  targets: targets.hasTargetsTarget ? targets.targetsTarget : null,
  target: targets.targetTargets,
  budget: targets.hasBudgetTarget ? targets.budgetTarget : null,
  reveal: targets.hasRevealTarget ? targets.revealTarget : null,
  lead: targets.leadTargets,
  trail: targets.trailTargets,
  warning: targets.hasWarningTarget ? targets.warningTarget : null,
})

export type Placing = {
  words: SignWords
  turn: Turn
  lead: number
  layout: Placement[]
  held: number | null
  aimed: number | null
  sending: boolean
  committed: boolean
}

export function placeSide(cards: HTMLElement[]): void {
  laneCardPlaces(cards.length).forEach(({ rank, count }, index) => {
    cards[index].style.setProperty("--lane-card-rank", String(rank))
    cards[index].style.setProperty("--lane-card-count", String(count))
  })
}

export function readTurn(
  board: Pick<LaneBoard, "lane" | "card">,
  caps: Pick<Turn, "budget" | "spent" | "mostCards" | "lanePlaces">,
): Turn {
  const number = (element: HTMLElement, key: string) => Number(element.dataset[key])
  return {
    ...caps,
    lanes: board.lane.map((lane) => ({
      number: number(lane, "lane"),
      count: number(lane, "count"),
      mine: { attack: number(lane, "mineAttack"), defence: number(lane, "mineDefence") },
      theirs: { attack: number(lane, "theirsAttack"), defence: number(lane, "theirsDefence") },
    })),
    hand: board.card.map((card) => ({
      index: number(card, "index"),
      attack: number(card, "attack"),
      defence: number(card, "defence"),
      cost: number(card, "cost"),
    })),
  }
}

export const shownCards = (board: Pick<LaneBoard, "card">): HTMLButtonElement[] =>
  board.card.filter((card) => !card.hidden)

export const laneStops = (lane: HTMLElement): HTMLElement[] =>
  Array.from(lane.querySelectorAll<HTMLElement>(".lanes-card__button"))

export function tappedSide(tap: HTMLElement): { cards: HTMLElement[]; lastLaid: HTMLElement | undefined } {
  const lane = tap.closest("[data-lane]")!
  const cards = laneStops(lane.querySelector<HTMLElement>(`.lanes-lane__side--${tap.dataset.side}`)!)
  return { cards, lastLaid: cards.filter((card) => card.closest(".lanes-card--laid")).at(-1) }
}

export function groupOf(board: LaneBoard, container: HTMLElement): HTMLElement[] {
  if (board.targets && container === board.targets) return board.target
  return board.lane.includes(container) ? laneStops(container) : shownCards(board)
}

export function focusStop(item: HTMLElement | undefined, group: HTMLElement[]): void {
  if (!item) return
  item.focus()
  if (group.includes(item)) rove(group)
}

export function arrowed(event: KeyboardEvent, items: HTMLElement[]): HTMLElement | undefined {
  const step = { ArrowLeft: -1, ArrowRight: 1 }[event.key]
  const from = items.indexOf(event.target as HTMLElement)
  if (!step || from < 0) return
  event.preventDefault()
  return items[(from + step + items.length) % items.length]
}

export function rove(items: HTMLElement[]): void {
  const stop =
    items.find((item) => item === document.activeElement) ?? items.find((item) => item.tabIndex === 0) ?? items[0]
  for (const item of items) item.tabIndex = item === stop ? 0 : -1
}

export function paint(board: LaneBoard, state: Placing): void {
  paintHand(board, state)
  paintLaid(board, state)
  paintLanes(board, state)
  paintTargets(board, state)
  paintScore(board, state)
  paintBudget(board, state)
  paintReveal(board, state)
  if (board.warning) board.warning.hidden = state.layout.length > 0 || state.committed
  for (const side of board.side) placeSide(Array.from(side.children) as HTMLElement[])
  rove(shownCards(board))
  for (const lane of board.lane) rove(laneStops(lane))
  if (board.target.length > 0) rove(board.target)
}

function paintHand(board: LaneBoard, { turn, layout, held, sending }: Placing): void {
  for (const card of board.card) {
    if (card.getAttribute("aria-pressed") === null) continue
    const index = Number(card.dataset.index)
    const laid = layout.some((placed) => placed.index === index)
    const over = !laid && overBudget(turn, layout, index)
    card.hidden = laid
    card.parentElement!.classList.toggle("lanes-card--empty", laid)
    card.classList.toggle("is-over-budget", over)
    card.setAttribute("aria-pressed", String(held === index))
    card.toggleAttribute("aria-disabled", false)
    if (sending) card.setAttribute("aria-disabled", "true")
    const name = (card.dataset.name ??= card.getAttribute("aria-label")!)
    card.setAttribute("aria-label", over ? `${name}, ${card.dataset.overBudget}` : name)
  }
}

function paintLaid(board: LaneBoard, { layout }: Placing): void {
  const laid = new Map<number, HTMLElement>()
  for (const side of board.mine) {
    for (const element of side.querySelectorAll<HTMLElement>(".lanes-card--laid")) {
      laid.set(Number(element.querySelector("button")!.dataset.index), element)
    }
  }
  for (const [index, element] of laid) {
    if (layout.some((placed) => placed.index === index && board.mine[placed.lane - 1] === element.parentElement))
      continue
    element.remove()
    laid.delete(index)
  }
  for (const { index, lane } of layout) {
    if (laid.has(index)) continue
    const template = board.laid.find((candidate) => Number(candidate.dataset.index) === index)!
    board.mine[lane - 1].append(template.content.cloneNode(true))
  }
}

function previewed({ turn, layout, held, aimed }: Placing): Placement[] {
  if (held === null || aimed === null || refusal(turn, layout, held, aimed)) return layout
  return [...layout, { index: held, lane: aimed }]
}

function paintLanes(board: LaneBoard, state: Placing): void {
  const { turn, layout, held, aimed } = state
  const preview = previewed(state)
  board.lane.forEach((lane, position) => {
    const number = position + 1
    const full = laneFull(turn, layout, number)
    const amount = figure(turn, preview, number)
    const shown = lane.querySelector<HTMLElement>("[data-duel-lanes-figure]")!
    shown.textContent = signed(amount)
    shown.classList.toggle("lanes-lane__figure--ahead", amount > 0)
    shown.classList.toggle("lanes-lane__figure--behind", amount < 0)
    shown.classList.toggle("lanes-lane__figure--even", amount === 0)
    const struck = dealt(turn, layout, number)
    lane.setAttribute(
      "aria-label",
      fill(lane.dataset.nameTemplate!, {
        mine: spokenSigned(struck.mine, state.words),
        theirs: spokenSigned(struck.theirs, state.words),
      }),
    )
    lane.querySelector<HTMLElement>("[data-duel-lanes-full]")!.hidden = held === null || !full
    lane.classList.toggle("is-open", held !== null && !full)
    lane.classList.toggle("is-aimed", held !== null && aimed === number && !full)
  })
}

function paintTargets(board: LaneBoard, { turn, layout, held, words }: Placing): void {
  if (!board.targets) return
  board.targets.hidden = held === null
  board.targets.closest(".lanes-board__field")!.classList.toggle("is-holding", held !== null)
  if (held === null) return
  const title = board.card.find((card) => Number(card.dataset.index) === held)!.dataset.title!
  board.target.forEach((target, position) => {
    const number = position + 1
    const full = laneFull(turn, layout, number)
    const struck = dealt(turn, [...layout, { index: held, lane: number }], number)
    target.toggleAttribute("aria-disabled", false)
    if (full) target.setAttribute("aria-disabled", "true")
    target.setAttribute(
      "aria-label",
      full
        ? target.dataset.fullName!
        : fill(target.dataset.nameTemplate!, {
            title,
            mine: spokenSigned(struck.mine, words),
            theirs: spokenSigned(struck.theirs, words),
          }),
    )
  })
}

function paintScore(board: LaneBoard, state: Placing): void {
  const { turn, lead, layout, held, committed } = state
  const shown = committed || layout.length > 0 || held !== null
  const now = litSegments(lead)
  const next = shown ? litSegments(projectedLead(turn, previewed(state), lead)) : now
  const stretch = (segments: HTMLElement[], from: number, to: number) => {
    segments.forEach((segment, index) => segment.classList.toggle("is-stretch", index < from !== index < to))
  }
  stretch(board.lead, now.lead, next.lead)
  stretch(board.trail, now.trail, next.trail)
}

function paintBudget(board: LaneBoard, { turn, layout }: Placing): void {
  if (!board.budget) return
  const spent = { spent: String(turn.budget - remaining(turn, layout)) }
  const { template, spokenTemplate } = board.budget.dataset
  board.budget.querySelector("[data-budget-shown]")!.textContent = fill(template!, spent)
  board.budget.querySelector("[data-budget-spoken]")!.textContent = fill(spokenTemplate!, spent)
}

function paintReveal(board: LaneBoard, { turn, layout, sending }: Placing): void {
  const button = board.reveal
  if (!button) return
  const nothing = layout.length === 0
  const room = nothing && hasRoom(turn)
  writeKeyLabel(button, sending ? button.dataset.sending! : button.dataset.label!)
  button.toggleAttribute("aria-disabled", false)
  if (sending || room) button.setAttribute("aria-disabled", "true")
  if (nothing) button.setAttribute("aria-describedby", room ? "lanes-reveal-nothing" : "lanes-reveal-no-room")
  else button.removeAttribute("aria-describedby")
}
