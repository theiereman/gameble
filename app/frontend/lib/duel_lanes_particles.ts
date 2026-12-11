export type Point = { x: number; y: number }

export type Burst = {
  count: number
  colours: string[]
  speed: [number, number]
  life: [number, number]
  angle?: [number, number]
  lift?: number
  gravity?: number
}

type Particle = {
  x: number
  y: number
  vx: number
  vy: number
  gravity: number
  size: number
  colour: string
  age: number
  life: number
}

const SIZES = [4, 4, 6, 6, 8]
const GRAVITY = 1500
const FADE = 0.4
const LONGEST_FRAME_S = 0.05

const between = ([low, high]: [number, number]) => low + Math.random() * (high - low)

const pick = <T>(choices: T[]): T => choices[Math.floor(Math.random() * choices.length)]

export const centreOf = (element: Element): Point => {
  const box = element.getBoundingClientRect()
  return { x: box.left + box.width / 2, y: box.top + box.height / 2 }
}

// Squares thrown from viewport points onto one canvas, by one loop that stops when none is left.
export function particlesOn(canvas: HTMLCanvasElement) {
  let live: Particle[] = []
  let frame = 0
  let last: number | null = null

  const stop = () => {
    window.cancelAnimationFrame(frame)
    frame = 0
    last = null
    live = []
    canvas.hidden = true
  }

  const step = (context: CanvasRenderingContext2D, now: number) => {
    const elapsed = last === null ? 0 : Math.min(LONGEST_FRAME_S, (now - last) / 1000)
    last = now
    context.clearRect(0, 0, canvas.width, canvas.height)
    live = live.filter((particle) => (particle.age += elapsed) < particle.life)
    if (live.length === 0 || !canvas.isConnected) return stop()
    for (const particle of live) {
      particle.vy += particle.gravity * elapsed
      particle.x += particle.vx * elapsed
      particle.y += particle.vy * elapsed
      context.globalAlpha = Math.min(1, (1 - particle.age / particle.life) / FADE)
      context.fillStyle = particle.colour
      context.fillRect(particle.x - particle.size / 2, particle.y - particle.size / 2, particle.size, particle.size)
    }
    frame = window.requestAnimationFrame((time) => step(context, time))
  }

  const fit = (context: CanvasRenderingContext2D): DOMRect => {
    canvas.hidden = false
    const box = canvas.getBoundingClientRect()
    const ratio = window.devicePixelRatio || 1
    const width = Math.round(box.width * ratio)
    const height = Math.round(box.height * ratio)
    if (canvas.width !== width || canvas.height !== height) {
      canvas.width = width
      canvas.height = height
    }
    context.setTransform(ratio, 0, 0, ratio, 0, 0)
    return box
  }

  return {
    burst(at: Point, burst: Burst): void {
      const context = canvas.getContext("2d")
      if (!context) return
      const box = fit(context)
      const styles = getComputedStyle(canvas)
      const colours = burst.colours.map((token) => styles.getPropertyValue(token).trim())
      for (let index = 0; index < burst.count; index++) {
        const angle = between(burst.angle ?? [0, 2 * Math.PI])
        const speed = between(burst.speed)
        live.push({
          x: at.x - box.left,
          y: at.y - box.top,
          vx: Math.cos(angle) * speed,
          vy: Math.sin(angle) * speed - (burst.lift ?? 0),
          gravity: burst.gravity ?? GRAVITY,
          size: pick(SIZES),
          colour: pick(colours),
          age: 0,
          life: between(burst.life),
        })
      }
      frame ||= window.requestAnimationFrame((time) => step(context, time))
    },
    clear(): void {
      canvas.getContext("2d")?.clearRect(0, 0, canvas.width, canvas.height)
      stop()
    },
  }
}

export type Particles = ReturnType<typeof particlesOn>
