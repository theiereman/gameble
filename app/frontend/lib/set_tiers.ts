export const SET_TIERS = [
  "bronze",
  "silver",
  "gold",
  "novice",
  "apprentice",
  "adept",
  "expert",
  "master",
  "complete",
] as const
export type SetTierName = (typeof SET_TIERS)[number]
