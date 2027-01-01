import { crumble, grainSheet } from "./duel_arena_crumble"
import { Defeat, SHATTERED } from "./duel_arena_defeat"
import { loseImage, type Loss } from "./duel_arena_image_loss"
import { LeadEffects, tonesOf, towards } from "./duel_arena_lead_effects"
import { between, clamp, colour, DUST, easeOut, ICE, LOSS, pick, spring, type Colour } from "./duel_arena_palette"
import { PixelLayer } from "./duel_arena_pixels"
import { BEATEN, portraitOf, WHOLE } from "./duel_arena_portrait"
import { foe, type Side } from "./duel_arena_replay"
import { cloneFirstElement } from "./templates"
import { CONQUERED, Victory } from "./duel_arena_victory"
import { wordOf } from "./duel_arena_word"

export type Blow = { from: HTMLElement; to: HTMLElement; standing: boolean; clash: boolean }

export const WIND_UP_MS = 160
export const BLOW_MS = 80
export const FOE_FLIES_MS = 200
export const SLAM_MS = 65

const PLACED = ":scope > .arena-hand__card"
const REVEALED = ":scope > .arena-slot__card:not(.arena-slot__card--gone)"
const RARITIES = ["common", "uncommon", "rare", "epic", "legendary"]
const SHAKE = [
  [0.9, -0.5],
  [-1, 0.6],
  [0.8, 0.7],
  [-0.9, -0.6],
  [0.7, -0.8],
  [-0.8, 0.5],
  [0.9, 0.3],
  [-0.7, -0.7],
  [0.8, 0.6],
  [-0.9, -0.2],
  [0.7, 0.4],
]

const sideOf = (slot: HTMLElement): Side => slot.dataset.side as Side

// What the board shows as a turn plays: cards that strike, lose their image or crumble, and pixels thrown over them.
export class BoardEffects {
  readonly layer: PixelLayer
  readonly lead: LeadEffects
  readonly defeat: Defeat
  readonly victory: Victory

  constructor(private readonly root: HTMLElement) {
    this.layer = new PixelLayer(root, root.querySelector<HTMLCanvasElement>(".arena__fx"))
    this.lead = new LeadEffects(root, this.layer)
    this.defeat = new Defeat(this.layer)
    this.victory = new Victory(this.layer)
  }

  prepare(): void {
    grainSheet(this.part<HTMLCanvasElement>("grit"))
  }

  clear(): void {
    this.layer.clear()
    this.dropBacks(this.root)
  }

  // Wind-up, blow, then back with a spring; two cards facing each other meet in the middle.
  strike({ from, to, standing, clash }: Blow): void {
    const card = this.cardIn(from)
    if (!card) return
    const up = towards(sideOf(from))
    const x = (Number(to.dataset.slot) - Number(from.dataset.slot)) * 90
    const y = up * (clash ? 0.26 : standing ? 0.57 : 0.74) * this.layer.slot.height
    this.layer.place(
      card,
      WIND_UP_MS,
      (p) => {
        const drawn = easeOut(p)
        return { x: -x * 0.16 * drawn, y: -up * 16 * drawn, wide: 1 + 0.03 * drawn, tall: 1 - 0.04 * drawn }
      },
      () =>
        this.layer.place(
          card,
          BLOW_MS,
          (p) => ({
            x: x * (-0.16 + 1.16 * p * p),
            y: -up * 16 + (y + up * 16) * p * p,
            wide: 1.03 - 0.06 * p,
            tall: 0.96 + 0.1 * p,
          }),
          () => this.layer.place(card, 320, (p) => ({ x: x * spring(p), y: y * spring(p) })),
        ),
    )
  }

  recoil({ from, to, clash }: Blow): void {
    const card = this.cardIn(to)
    if (card && !clash) this.layer.place(card, 320, (p) => ({ y: towards(sideOf(from)) * 12 * spring(p) }))
  }

  hurt(slot: HTMLElement, amount: number, killed: boolean): void {
    const { x, y } = this.layer.centre(slot)
    const reach = this.layer.slot.height * 0.48
    this.loseImage(slot, {
      towards: towards(foe(sideOf(slot))),
      ms: killed ? 260 : 340,
      slip: killed ? 20 : 12,
      force: killed ? 0.6 : 0.38,
    })
    for (let i = 0; i < (killed ? 22 : 12); i++) {
      const aside = i & 1 ? 1 : -1
      this.layer.throw({
        x: x + aside * 42,
        y: y + between(-reach, reach),
        vx: aside * between(140, 460),
        vy: 0,
        drag: 5.5,
        dash: true,
        width: Math.round(between(3, 22)),
        colour: pick([ICE[0], ICE[1], ICE[2], ICE[2]]),
        wait: between(0, 110),
        life: between(160, 380),
      })
    }
    if (amount <= 0) return
    this.layer.show(
      800,
      (p, elapsed) =>
        this.layer.write(
          `-${amount}`,
          x + 8,
          y - 6 - easeOut(clamp(elapsed / 240)) * 16,
          elapsed < 50 ? 5 : elapsed < 100 ? 4 : 3,
          elapsed < 50 ? [LOSS[0], LOSS[0], LOSS[0]] : LOSS,
          p > 0.8 ? (1 - p) * 5 : 1,
        ),
      { delay: 40 },
    )
  }

  // An empty slot: nothing stops the blow, only its frame takes it.
  through(slot: HTMLElement): void {
    const { x, y } = this.layer.centre(slot)
    const side = foe(sideOf(slot))
    const tones = tonesOf(side)
    this.layer.show(170, (_, elapsed) =>
      this.frame(
        x,
        y,
        elapsed < 50 ? 0 : elapsed < 100 ? -4 : -8,
        tones[elapsed < 50 ? 0 : 2],
        elapsed < 100 ? 1 : 0.5,
      ),
    )
    for (let i = 0; i < 10; i++)
      this.layer.throw({
        x: x + between(-38, 38),
        y: y - towards(side) * 20,
        vx: 0,
        vy: towards(side) * between(120, 420),
        drag: 6,
        dash: true,
        height: Math.round(between(3, 14)),
        colour: pick(ICE.slice(0, 3)),
        wait: between(0, 60),
        life: between(140, 300),
      })
  }

  gained(from: HTMLElement, side: Side, figure: string, below = 0): void {
    const { x, y } = this.layer.centre(from)
    const tones = tonesOf(side)
    this.layer.show(720, (p, elapsed) =>
      this.layer.write(
        figure,
        x,
        y + below - easeOut(clamp(elapsed / 220)) * 12,
        elapsed < 50 ? 4 : 3,
        elapsed < 50 ? [tones[0], tones[0], tones[0]] : tones,
        p > 0.8 ? (1 - p) * 5 : 1,
      ),
    )
  }

  crumble(slot: HTMLElement): void {
    const card = this.cardIn(slot)
    const grit = this.part<HTMLCanvasElement>("grit")
    if (!card || !grit) return
    crumble(card, grit, this.layer, this.rimOf(card))
  }

  // The whole board blows up, and its debris spells the verdict.
  shatter(verdict: HTMLElement | null): void {
    const { portrait, word } = this.spelling(verdict)
    if (!portrait || !word) return
    this.defeat.play(portrait, word)
    this.root.classList.add(SHATTERED)
    this.shake(10, 0, 520)
  }

  // The beaten side breaks up from the bar, whose wave lifts the winner's cards, and its debris spells the verdict.
  conquer(verdict: HTMLElement | null): void {
    const { portrait, word } = this.spelling(verdict, BEATEN)
    const track = this.root.querySelector(".arena-track")
    if (!portrait || !word || !track) return
    this.victory.play(portrait, word, this.layer.centre(track).y)
    this.root.classList.add(CONQUERED)
    this.shake(6, 0, 420)
    for (const slot of this.root.querySelectorAll<HTMLElement>('.arena-slot[data-side="mine"]')) {
      const card = this.cardIn(slot)
      if (card) this.layer.place(card, 420, (p) => ({ y: -12 * Math.sin(Math.PI * easeOut(p)) }))
    }
  }

  private spelling(verdict: HTMLElement | null, seen = WHOLE) {
    const [sheet, letters] = [this.part<HTMLCanvasElement>("grit"), this.part<HTMLCanvasElement>("grit")]
    const { width, height } = this.layer.size()
    return {
      portrait: sheet && portraitOf(this.root, sheet, width, height, seen),
      word: verdict && letters && wordOf(verdict, letters, { width: width * 0.66, height: height * 0.5 }),
    }
  }

  // A card the opponent places leaves their hand face down and drops into its slot.
  fly(slot: HTMLElement): void {
    const back = this.root.querySelector<HTMLElement>(".arena-foe-hand > :last-child")?.cloneNode(true) as
      HTMLElement | undefined
    if (!back) return
    const hand = this.root.querySelector(".arena-foe-hand")!
    const from = this.layer.centre(hand)
    const to = this.layer.centre(slot)
    const [x, y] = [(from.x - to.x) * 2, -to.y * 2]
    back.classList.add("arena-slot__flying")
    slot.append(back)
    this.layer.place(
      back,
      FOE_FLIES_MS,
      (p) => {
        const left = 1 - easeOut(p)
        const size = 1.05 - 0.35 * left
        return {
          x: x * left,
          y: y * left - 14 * (1 - left),
          wide: size,
          tall: size,
          turn: clamp(x * 0.02, -7, 7) * left,
        }
      },
      () =>
        this.layer.place(back, SLAM_MS, (p) => {
          const size = 1.05 - 0.05 * p * p
          return { y: -14 * (1 - p * p), wide: size, tall: size }
        }),
    )
  }

  // A card on its way to a slot travels with its image off, for its landing to switch it on.
  darken(card: HTMLElement): HTMLElement | null {
    this.light(card)
    const veil = this.part("kindle")
    if (veil) card.append(veil)
    return veil
  }

  light(card: HTMLElement): void {
    card.querySelectorAll(".arena-kindle").forEach((veil) => veil.remove())
  }

  // The rarer the card, the harder it slams; its image then switches on from top to bottom.
  slam(slot: HTMLElement): void {
    this.dropBacks(slot)
    const card = this.cardIn(slot)
    if (!card) return
    const { x, y } = this.layer.centre(slot)
    const rim = this.rimOf(card)
    const rank = this.rankOf(card)
    this.shake(1 + rank * 0.6, 25 + rank * 8, 200)
    this.raiseDust(x, y + this.layer.slot.height * 0.49, 6 + rank * 2)
    this.layer.place(card, 220, (p) => ({ y: 5 * spring(p), wide: 1 + 0.02 * spring(p), tall: 1 - 0.025 * spring(p) }))
    this.layer.show(200, (p, elapsed) =>
      this.frame(
        x,
        y,
        elapsed < 40 ? 2 : elapsed < 80 ? 4 : elapsed < 130 ? 6 : 7,
        elapsed < 40 ? ICE[0] : rim,
        elapsed < 80 ? 1 : 1.1 - p,
      ),
    )
    this.loseImage(slot, { towards: -1, ms: 260, slip: 0, force: 0.07 + rank * 0.02 })
    this.kindle(card, 220 + rank * 16, rim)
  }

  shake(reach: number, hold: number, ms: number): void {
    this.layer.hold(hold)
    const { root } = this
    this.layer.move(
      this,
      ms,
      (p) => {
        const beat = Math.floor(p * 12) - 1
        if (beat < 0) return
        const [x, y] = SHAKE[Math.min(SHAKE.length - 1, beat)]
        const left = (1 - (beat + 1) / 12) ** 1.6 * reach * this.layer.scale
        root.style.translate = `${Math.round(x * left)}px ${Math.round(y * left)}px`
      },
      { clean: () => root.style.removeProperty("translate") },
    )
  }

  private loseImage(slot: HTMLElement, loss: Loss): void {
    const card = this.cardIn(slot)?.querySelector<HTMLElement>(".arena-card:not(.arena-tube__frame)")
    const tube = this.part("tube")
    if (card && tube) loseImage(card, tube, this.layer, loss)
  }

  private kindle(card: HTMLElement, ms: number, rim: Colour): void {
    const veil = card.querySelector<HTMLElement>(".arena-kindle") ?? this.darken(card)
    if (!veil) return
    const height = card.offsetHeight
    const { x, y } = this.layer.centre(card)
    const { slot } = this.layer
    let sparked = 0
    this.layer.move(
      veil,
      ms,
      (p) => {
        const lit = p * (2 - p)
        veil.style.translate = `0 ${Math.round(height * lit)}px`
        veil.style.height = `${height - Math.round(height * lit)}px`
        if (lit - sparked < 0.06) return
        sparked = lit
        for (const way of [-1, 1])
          this.layer.throw({
            x: x + (way * slot.width) / 2,
            y: y + slot.height * (lit - 0.5),
            vx: way * between(40, 150),
            vy: 0,
            drag: 5,
            dash: true,
            width: Math.round(between(2, 8)),
            colour: pick([ICE[1], ICE[2], rim]),
            life: between(140, 260),
          })
      },
      { clean: () => veil.remove() },
    )
  }

  private raiseDust(x: number, y: number, count: number): void {
    for (let i = 0; i < count; i++) {
      const aside = i & 1 ? 1 : -1
      const size = pick([2, 3, 4])
      this.layer.throw({
        x: x + aside * 36 + between(-5, 5),
        y,
        vx: aside * between(30, 130),
        vy: -between(20, 90),
        gravity: 250,
        width: size,
        height: size,
        colour: pick(DUST),
        life: between(350, 650),
      })
    }
  }

  private frame(x: number, y: number, out: number, tone: Colour, density: number): void {
    const { width, height } = this.layer.slot
    const [left, top] = [x - width / 2 - out, y - height / 2 - out]
    this.layer.outline(left, top, width + out * 2, Math.round(height) + out * 2, tone, density)
  }

  // A card that fell stays hidden in its slot until the next turn, under the one placed there since.
  private cardIn(slot: HTMLElement): HTMLElement | null {
    return slot.querySelector<HTMLElement>(PLACED) ?? slot.querySelector<HTMLElement>(REVEALED)
  }

  private rankOf(card: HTMLElement): number {
    const face = card.querySelector(".arena-card")
    return Math.max(1, RARITIES.findIndex((rarity) => face?.classList.contains(`arena-card--${rarity}`)) + 1)
  }

  private dropBacks(within: HTMLElement): void {
    within.querySelectorAll(".arena-slot__flying").forEach((back) => back.remove())
  }

  private rimOf(card: HTMLElement): Colour {
    const rim = getComputedStyle(card.querySelector(".arena-card") ?? card)
      .getPropertyValue("--arena-rarity")
      .trim()
    return /^#[0-9a-f]{6}$/i.test(rim) ? colour(rim) : ICE[2]
  }

  private part<T extends HTMLElement = HTMLElement>(name: string): T | null {
    const template = this.root.querySelector<HTMLTemplateElement>(`template[data-arena-part="${name}"]`)
    return template && cloneFirstElement<T>(template)
  }
}
