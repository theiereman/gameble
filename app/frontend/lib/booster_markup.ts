import type { BoosterMarket } from "./booster_market"
import type { BoosterBank } from "./booster_types"
import { RARITIES, type Rarity } from "./card_types"
import type { CardBackView, OpeningAnswer, OpeningCard, OpeningSetTier, SetThreshold } from "./opening"
import { SET_TIERS, type SetTierName } from "./set_tiers"

export type Dataset = Readonly<Record<string, string | undefined>>

export type OpenedMarkup = {
  pack: Dataset | null
  cards: readonly Dataset[]
  setTiers: readonly Dataset[]
  bank: BoosterBank
}

const NO_COUNTS: Record<Rarity, number> = { common: 0, uncommon: 0, rare: 0, epic: 0, legendary: 0 }

const whole = (value: string | undefined): number => Number.parseInt(value ?? "", 10) || 0

const tierOf = (value: string | undefined): Rarity =>
  RARITIES.includes(value as Rarity) ? (value as Rarity) : "common"

const setTierOf = (value: string | undefined): SetTierName | null =>
  SET_TIERS.includes(value as SetTierName) ? (value as SetTierName) : null

export function bankFrom(data: Dataset): BoosterBank {
  const nextPackSize = whole(data.nextPackSize)
  const nextSpecialSize = whole(data.nextSpecialSize)
  return {
    available: whole(data.available),
    special: whole(data.special),
    openable: whole(data.openable),
    reserveFull: data.reserveFull === "true",
    nextSpecialKind: data.nextSpecialKind || null,
    nextAvailableAt: data.nextAvailableAt || null,
    serverTime: data.serverTime ?? "",
    nextPackSize: nextPackSize > 0 ? nextPackSize : null,
    nextSpecialSize: nextSpecialSize > 0 ? nextSpecialSize : null,
  }
}

export function marketFrom(data: Dataset | null): BoosterMarket {
  if (!data) return {}
  const byTier = (prefix: string, tiers: readonly Rarity[]): Partial<Record<Rarity, number>> =>
    Object.fromEntries(
      tiers.flatMap((tier) => {
        const value = data[`${prefix}${tier[0]!.toUpperCase()}${tier.slice(1)}`]
        return value === undefined ? [] : [[tier, whole(value)]]
      }),
    )
  return {
    entrustUrl: data.entrustUrl ?? "",
    sellUrl: data.sellUrl ?? "",
    settings: data.settings ?? "",
    duration: whole(data.duration),
    entrustment: byTier("entrustment", RARITIES),
    minimumPrice: byTier("minimumPrice", RARITIES),
  }
}

export function cardFrom(data: Dataset): OpeningCard {
  return {
    slug: data.slug ?? "",
    season: whole(data.season),
    tier: tierOf(data.tier),
    coverUrl: data.coverUrl ?? "",
    coverDepths: JSON.parse(data.coverDepths ?? "[]"),
    title: data.title ?? "",
    number: data.number ?? "",
    year: data.year ? whole(data.year) : null,
    label: data.label ?? data.title ?? "",
    goals: data.goals ?? "",
    firstCopy: data.firstCopy === "true",
    faces: { s: "", m: "", xl: "" },
  }
}

export function thresholdsFrom(text: string | undefined): SetThreshold[] {
  return (text ?? "").split(/\s+/).flatMap((pair) => {
    const [name, required] = pair.split(":")
    const tier = setTierOf(name)
    return tier && required ? [{ tier, required: whole(required) }] : []
  })
}

export function setTierFrom(data: Dataset): OpeningSetTier | null {
  const tier = setTierOf(data.tier)
  if (!tier) return null
  return {
    kind: data.kind ?? "",
    key: data.key ?? "",
    name: data.name ?? "",
    tier,
    required: whole(data.required),
    held: whole(data.held),
    total: whole(data.total),
    thresholds: thresholdsFrom(data.thresholds),
    url: data.url ?? "",
  }
}

export function cardBackFrom(pack: Dataset): CardBackView {
  const { cardBackS: s, cardBackM: m, cardBackXl: xl } = pack
  const season = Number(pack.cardBackSeason)
  return {
    key: pack.cardBack ?? "standard",
    urls: s && m && xl ? { s, m, xl } : null,
    ...(Number.isInteger(season) && season > 0 ? { season } : {}),
  }
}

export function openedFrom({ pack, cards, setTiers, bank }: OpenedMarkup): OpeningAnswer | null {
  if (!pack?.token || cards.length === 0) return null
  return {
    pack: { token: pack.token, kind: pack.kind ?? "", cardBack: cardBackFrom(pack), url: pack.url ?? "" },
    cards: cards.map(cardFrom),
    bank: {
      available: bank.available,
      special: bank.special,
      openable: bank.openable,
      reserveFull: bank.reserveFull,
      nextSpecialKind: bank.nextSpecialKind,
      nextAvailableAt: bank.nextAvailableAt,
      scheduledAt: [],
      nextPackSize: bank.nextPackSize,
      nextSpecialSize: bank.nextSpecialSize,
    },
    serverTime: bank.serverTime,
    tierCountsBefore: { ...NO_COUNTS },
    setTiers: setTiers.flatMap((data) => setTierFrom(data) ?? []),
    goalsReached: [],
  }
}
