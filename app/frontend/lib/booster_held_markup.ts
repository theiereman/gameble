import type { HeldCapsules } from "./booster_types"
import { cardBackFrom, cardFrom } from "./booster_markup"
import { RARITIES, type Rarity } from "./card_types"
import type { HeldCapsule, OpeningCard } from "./opening"
import { serverTemplate, templateMarkup } from "./server_html"

const FACE_SIZES = ["s", "m", "xl"] as const

const whole = (value: string | undefined): number => Number.parseInt(value ?? "", 10) || 0

function cardsOf(parts: readonly HTMLTemplateElement[]): OpeningCard[] {
  return parts
    .filter((part) => part.dataset.part === "card")
    .map((card) => {
      const faces = { s: "", m: "", xl: "" }
      for (const face of parts) {
        const size = face.dataset.size as (typeof FACE_SIZES)[number]
        if (face.dataset.part === "face" && face.dataset.index === card.dataset.index && FACE_SIZES.includes(size))
          faces[size] = templateMarkup(face)
      }
      return { ...cardFrom(card.dataset), faces }
    })
}

export function heldFromTemplate(template: HTMLTemplateElement): HeldCapsule | null {
  const { token } = template.dataset
  const cards = cardsOf(Array.from(template.content.children) as HTMLTemplateElement[])
  if (!token || cards.length === 0) return null
  const tierCountsBefore = Object.fromEntries(
    RARITIES.map((tier) => [tier, whole(template.dataset[`tierCount${tier[0]!.toUpperCase()}${tier.slice(1)}`])]),
  ) as Record<Rarity, number>
  return {
    pack: {
      token,
      kind: template.dataset.kind ?? "",
      cardBack: cardBackFrom(template.dataset),
      url: template.dataset.url ?? "",
      revealUrl: template.dataset.revealUrl ?? "",
    },
    cards,
    tierCountsBefore,
  }
}

export function heldFromHtml(html: string): HeldCapsule | null {
  const template = serverTemplate(html).content.firstElementChild
  return template instanceof HTMLTemplateElement ? heldFromTemplate(template) : null
}

export function heldOfTemplates(templates: readonly HTMLTemplateElement[]): HeldCapsules {
  const held = (reserve: string): HeldCapsule | null => {
    const template = templates.find((candidate) => candidate.dataset.reserve === reserve)
    return template ? heldFromTemplate(template) : null
  }
  return { standard: held("standard"), special: held("special") }
}
