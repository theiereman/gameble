import { handRestored, start, type BoosterState, type Reserve } from "./booster"
import type { HeldCapsules } from "./booster_types"
import { bankFrom, openedFrom, type Dataset } from "./booster_markup"
import { celebrationRemembered, readLayout, rememberedPack } from "./booster_page"
import { loadOpened, loadQueue } from "./opening_queue"

export type ServerMarkup = Readonly<{
  bank: Dataset
  reserve: Reserve
  held: HeldCapsules
  pack: Dataset | null
  cards: readonly Dataset[]
  setTiers: readonly Dataset[]
}>

export function startingState({ bank: bankData, reserve, held, pack, cards, setTiers }: ServerMarkup): BoosterState {
  const bank = bankFrom(bankData)
  const now = performance.now()
  const fresh = start({
    bank,
    reserve,
    held,
    confirming: loadQueue(),
    openedTokens: loadOpened(),
    opened: openedFrom({ pack, cards, setTiers, bank }),
    layout: readLayout(),
    now,
    celebrationRemembered: celebrationRemembered(),
    preview: document.documentElement.hasAttribute("data-turbo-preview"),
  })
  return handRestored(fresh, held, rememberedPack(), now)
}
