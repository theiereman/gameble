import type { Rarity } from "./card_types"

export type ToastAction = { label: string; href: string; download?: string }

export type ToastDetail = {
  message: string
  title?: string
  tone?: "notice" | "alert"
  action?: ToastAction
}

export type TierRevealedDetail = { tier: Rarity; counts: Record<Rarity, number> }

export type BankChangedDetail = {
  available: number
  special: number
  reserveFull: boolean
  nextAvailableAt: string | null
  serverTime: string
}

export type NavigationLockedDetail = { locked: boolean }

export type OpeningRevealingDetail = { revealing: boolean }

export type CardDealtDetail = { index: number }

export type CapsuleChargingDetail = { level: 1 | 2 | 3 }

export type StreamUpdatedDetail = Record<string, never>

export type SheetShownDetail = { shown: boolean }

export type TouchHeldDetail = { held: boolean }

export type TopBarPanel = "bell" | "menu"

export type TopBarPanelDetail = { panel: TopBarPanel | null }

export type MenuThemeChosenDetail = { theme: string | null }

export type PhoneBackChangedDetail = { href: string }

export type ChromeElementRequest = { answer: (element: HTMLElement | null) => void }

export interface GamebleEventMap {
  "gameble:toast": ToastDetail
  "gameble:tier-revealed": TierRevealedDetail
  "gameble:capsule-touched": null
  "gameble:capsule-charging": CapsuleChargingDetail
  "gameble:capsule-burst": null
  "gameble:card-dealt": CardDealtDetail
  "gameble:bank-changed": BankChangedDetail
  "gameble:navigation-locked": NavigationLockedDetail
  "gameble:opening-revealing": OpeningRevealingDetail
  "gameble:trades-updated": StreamUpdatedDetail
  "gameble:friends-updated": StreamUpdatedDetail
  "gameble:conversations-updated": StreamUpdatedDetail
  "gameble:reactions-updated": StreamUpdatedDetail
  "gameble:bank-updated": StreamUpdatedDetail
  "gameble:market-updated": StreamUpdatedDetail
  "gameble:listing-updated": StreamUpdatedDetail
  "gameble:duels-updated": StreamUpdatedDetail
  "gameble:squads-updated": StreamUpdatedDetail
  "gameble:profile-updated": StreamUpdatedDetail
  "gameble:library-updated": StreamUpdatedDetail
  "gameble:rewards-updated": StreamUpdatedDetail
  "gameble:staff-queue-updated": StreamUpdatedDetail
  "gameble:sheet-shown": SheetShownDetail
  "gameble:touch-held": TouchHeldDetail
  "gameble:screen-shown": null
  "gameble:booster-changed": null
  "gameble:top-bar-panel": TopBarPanelDetail
  "gameble:menu-theme-chosen": MenuThemeChosenDetail
  "gameble:phone-back-changed": PhoneBackChangedDetail
  "gameble:home-link-requested": ChromeElementRequest
  "gameble:booster-tab-requested": ChromeElementRequest
}

export type GamebleEventName = keyof GamebleEventMap

export function dispatchGameble<K extends GamebleEventName>(
  name: K,
  detail: GamebleEventMap[K],
  target: EventTarget = window,
): void {
  target.dispatchEvent(new CustomEvent(name, { detail }))
}

export function askChromeElement(
  name: "gameble:home-link-requested" | "gameble:booster-tab-requested",
): HTMLElement | null {
  let found: HTMLElement | null = null
  dispatchGameble(name, {
    answer: (element) => {
      found = element
    },
  })
  return found
}

export function onGameble<K extends GamebleEventName>(
  name: K,
  listener: (detail: GamebleEventMap[K], event: CustomEvent<GamebleEventMap[K]>) => void,
  target: EventTarget = window,
): () => void {
  const handler = (event: Event): void => {
    const custom = event as CustomEvent<GamebleEventMap[K]>
    listener(custom.detail, custom)
  }
  target.addEventListener(name, handler)
  return () => target.removeEventListener(name, handler)
}
