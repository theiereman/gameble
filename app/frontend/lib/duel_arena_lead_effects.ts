import { between, clamp, LIME, LOSS, pick, type Colour } from "./duel_arena_palette"
import type { PixelLayer, Spot } from "./duel_arena_pixels"
import type { Side } from "./duel_arena_replay"

export const POINT_FLIES_MS = 300

export const towards = (side: Side): 1 | -1 => (side === "mine" ? -1 : 1)
export const tonesOf = (side: Side): Colour[] => (side === "mine" ? LIME : LOSS)
export const pointGap = (count: number): number => Math.min(34, 260 / count)

// The pixels thrown over the score bar: points that reach it, each notch they push, and its lock once the duel is won.
export class LeadEffects {
  constructor(
    private readonly root: HTMLElement,
    private readonly layer: PixelLayer,
  ) {}

  // One grain of light a point, each along its own curve to wherever the end of the bar is by then.
  points(from: HTMLElement, side: Side, amount: number): void {
    const { x, y } = this.layer.centre(from)
    const tones = tonesOf(side)
    for (let i = 0; i < amount; i++) {
      const start = { x: x + between(-30, 30), y: y + between(-34, 34) }
      const bend = between(-46, 46)
      const curve = (p: number): Spot => {
        const end = this.leadEnd()
        const k = p * p * (1.6 - 0.6 * p)
        const middle = { x: (start.x + end.x) / 2 + bend, y: (start.y + end.y) / 2 }
        const along = (a: number, b: number, c: number) => (1 - k) ** 2 * a + 2 * k * (1 - k) * b + k * k * c
        return { x: along(start.x, middle.x, end.x), y: along(start.y, middle.y, end.y) }
      }
      this.layer.show(
        POINT_FLIES_MS,
        (p) => {
          for (let trail = 14; trail >= 0; trail--) {
            const at = p - trail * 0.02
            if (at < 0) continue
            const spot = curve(at)
            const size = trail < 2 ? 4 : trail < 6 ? 3 : trail < 10 ? 2 : 1
            const tone = tones[trail < 2 ? 0 : trail < 5 ? 1 : 2]
            this.layer.fill(spot.x - size / 2, spot.y - size / 2, size, size, tone)
          }
        },
        { delay: i * pointGap(amount), fine: true },
      )
    }
  }

  notch(side: Side): void {
    const { x, y } = this.leadEnd()
    const tones = tonesOf(side)
    this.layer.show(70, () => this.layer.fill(x - 1, y - 5, 2, 10, tones[0]))
    for (const way of [-1, 1])
      this.layer.throw({
        x,
        y: y + way * 4,
        vx: -towards(side) * between(10, 70),
        vy: way * between(20, 70),
        drag: 4,
        colour: pick(tones),
        life: between(180, 340),
      })
    const figure = this.root.querySelector<HTMLElement>(".arena-track__lead")
    if (figure) this.layer.place(figure, 130, (p) => ({ y: -5 * (1 - p) }))
  }

  // The bar locks on the winner's side: a streak runs to its end, which flashes and throws sparks.
  lockBar(winner: Side): void {
    const middle = this.leadEnd(0)
    const end = this.leadEnd(100 * -towards(winner))
    const tones = tonesOf(winner)
    const way = Math.sign(end.x - middle.x)
    this.layer.show(
      200,
      (p) => {
        const head = middle.x + (end.x - middle.x) * p * p
        const long = 34 * p + 6
        for (let i = 0; i < long; i++)
          this.layer.fill(head - way * i, middle.y - 3, 1, 6, tones[i < 8 ? 0 : 1], 1 - i / long)
      },
      { fine: true },
    )
    const left = Math.min(middle.x, end.x)
    this.layer.show(
      180,
      (_, elapsed) => {
        const out = elapsed < 60 ? 2 : elapsed < 120 ? 5 : 8
        const width = Math.round(Math.abs(end.x - middle.x)) + 2 * out
        const tone = tones[elapsed < 60 ? 0 : 2]
        this.layer.outline(left - out, middle.y - 3 - out, width, 6 + 2 * out, tone, elapsed < 120 ? 1 : 0.5)
      },
      { delay: 200 },
    )
    for (let i = 0; i < 26; i++) {
      const size = pick([1, 1, 2, 2, 3])
      this.layer.throw({
        x: end.x + between(-6, 6),
        y: end.y + between(-4, 4),
        vx: -way * between(10, 220),
        vy: between(-150, 90),
        gravity: 260,
        drag: 1,
        width: size,
        height: size,
        colour: pick(tones),
        wait: 200,
        life: between(400, 800),
      })
    }
  }

  // The ends of the bar close in: each throws sparks towards the middle.
  tighten(): void {
    const wall = this.wall()
    for (const way of [-1, 1]) {
      const { x, y } = this.leadEnd(way * wall)
      this.layer.show(90, () => this.layer.fill(x - 1, y - 7, 2, 14, LOSS[0]))
      for (let i = 0; i < 12; i++)
        this.layer.throw({
          x,
          y: y + between(-6, 6),
          vx: -way * between(20, 150),
          vy: between(-70, 50),
          gravity: 160,
          drag: 3,
          width: pick([1, 2]),
          colour: pick(LOSS),
          life: between(220, 460),
        })
    }
  }

  // Where the bar ends now, in hundredths of what it was when the duel began.
  private wall(): number {
    const { goal, full } = this.root.querySelector<HTMLElement>(".arena-track")?.dataset ?? {}
    return goal && full ? (Number(goal) * 100) / Number(full) : 100
  }

  private leadEnd(percent?: number): Spot {
    const track = this.root.querySelector<HTMLElement>(".arena-track")
    if (!track) return { x: 0, y: 0 }
    const full = Number(track.dataset.full) || 100
    const wall = this.wall()
    const lead = clamp(percent ?? (Number(track.dataset.shown ?? track.dataset.lead) * 100) / full, -wall, wall)
    const { x, y } = this.layer.centre(track)
    return { x: x + (track.offsetWidth * lead) / 200 / (2 * this.layer.scale), y }
  }
}
