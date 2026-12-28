// The drawing of each action a button shows without words, once for both of its sizes: 16 pixels on a
// wide screen, 20 on a phone, one art pixel per CSS pixel. Strokes are laid on a 15-unit square, so they
// are 2 pixels thick at either size, and every drawing is centred in its box.

const SPAN = 14
const STROKE = 2
const ACTION_ICON_SIZES = { small: 16, large: 20 }

class Pen {
  constructor(size) {
    this.size = size
    this.pixels = new Set()
  }

  at(units) {
    return Math.round((units * (this.size - STROKE)) / SPAN)
  }

  dot(x, y) {
    for (let i = 0; i < STROKE; i++) for (let j = 0; j < STROKE; j++) this.pixels.add(`${x + i},${y + j}`)
  }

  line(...points) {
    const stops = points.map(([x, y]) => [this.at(x), this.at(y)])
    stops.slice(1).forEach(([toX, toY], index) => {
      const [fromX, fromY] = stops[index]
      const steps = Math.max(Math.abs(toX - fromX), Math.abs(toY - fromY)) || 1
      for (let step = 0; step <= steps; step++)
        this.dot(Math.floor(fromX + ((toX - fromX) * step) / steps + 0.5), Math.floor(fromY + ((toY - fromY) * step) / steps + 0.5))
    })
    return this
  }

  box(left, top, width, height) {
    const [right, bottom] = [left + width - 1, top + height - 1]
    this.keep((x, y) => x < this.at(left) || x >= this.at(right) + STROKE || y < this.at(top) || y >= this.at(bottom) + STROKE)
    return this.line([left, top], [right, top], [right, bottom], [left, bottom], [left, top])
  }

  ellipse(radiusX, radiusY = 15) {
    const centre = (this.size - 1) / 2
    const scale = this.size / 30
    const inside = (x, y, a, b) => ((x - centre) / a) ** 2 + ((y - centre) / b) ** 2 <= 1
    for (let x = 0; x < this.size; x++)
      for (let y = 0; y < this.size; y++)
        if (inside(x, y, radiusX * scale, radiusY * scale) && !inside(x, y, radiusX * scale - STROKE, radiusY * scale - STROKE))
          this.pixels.add(`${x},${y}`)
    return this
  }

  fill(...points) {
    const corners = points.map(([x, y]) => [this.at(x) + STROKE / 2, this.at(y) + STROKE / 2])
    const inside = (x, y) =>
      corners.reduce((within, [fromX, fromY], index) => {
        const [toX, toY] = corners[(index + 1) % corners.length]
        const crossed = fromY > y !== toY > y && x < ((toX - fromX) * (y - fromY)) / (toY - fromY) + fromX
        return crossed ? !within : within
      }, false)
    for (let x = 0; x < this.size; x++)
      for (let y = 0; y < this.size; y++) if (inside(x + 0.5, y + 0.5)) this.pixels.add(`${x},${y}`)
    return this
  }

  keep(kept) {
    this.pixels = new Set([...this.pixels].filter((pixel) => kept(...pixel.split(",").map(Number))))
    return this
  }

  opening(left, top, bottom) {
    const share = (pixel) => pixel / (this.size - 1)
    return this.keep((x, y) => share(x) <= left || share(y) <= top || share(y) >= bottom)
  }

  mirror() {
    for (const pixel of [...this.pixels]) {
      const [x, y] = pixel.split(",").map(Number)
      this.pixels.add(`${this.size - 1 - x},${y}`)
    }
    return this
  }

  behind(front) {
    const near = [-1, 0, 1]
    this.keep((x, y) => !near.some((i) => near.some((j) => front.pixels.has(`${x + i},${y + j}`))))
    front.pixels.forEach((pixel) => this.pixels.add(pixel))
    return this
  }

  rows(name) {
    const inked = [...this.pixels].map((pixel) => pixel.split(",").map(Number))
    for (const axis of [0, 1]) {
      const places = inked.map((pixel) => pixel[axis])
      const [before, after] = [Math.min(...places), this.size - 1 - Math.max(...places)]
      if (before < 0 || before !== after) throw new Error(`action-${name}: not centred in ${this.size} pixels`)
    }
    return Array.from({ length: this.size }, (_, y) =>
      Array.from({ length: this.size }, (_, x) => (this.pixels.has(`${x},${y}`) ? "c" : ".")).join(""))
  }
}

const REPOST_CURVE = [[0, 13], [0, 11], [0.05, 10.22], [0.2, 9.45], [0.46, 8.7], [0.8, 8], [1.24, 7.35], [1.76, 6.76],
  [2.35, 6.24], [3, 5.8], [3.7, 5.46], [4.45, 5.2], [5.22, 5.05], [6, 5], [14, 5]]
const FLIP_CURVE = Array.from({ length: 19 }, (_, step) => (step * 5 * Math.PI) / 180)
  .map((angle) => [7 - 7 * Math.cos(angle), 7 + 4 * Math.sin(angle)])

const ACTIONS = {
  repost: ["an arrow turning right", (pen) => pen().line(...REPOST_CURVE).line([10, 1], [14, 5], [10, 9])],
  entrust: ["a card laid on an open hand", (pen) => pen().box(4, 0, 7, 8).line([0, 9], [0, 14]).line([8, 11], [3, 11], [3, 14], [10, 14], [14, 11])],
  sell: ["a price tag", (pen) => pen().line([7, 0], [14, 0], [14, 7], [7, 14], [0, 7], [7, 0]).box(9, 3, 3, 3)],
  order: ["a shopping cart", (pen) => pen().line([0, 0], [2, 0], [4, 10], [13, 10]).line([3, 3], [14, 3], [13, 7], [4, 7])
    .box(4.67, 13.2, 1.78, 1.78).box(11, 13.2, 1.78, 1.78)],
  showcase: ["a card between two others", (pen) => pen().line([4, 3], [0, 4], [2, 13], [4, 12.5]).mirror().behind(pen().box(4, 1, 7, 13))],
  trade: ["two opposed arrows", (pen) => pen().line([0, 4], [14, 4]).line([11, 1], [14, 4], [11, 7]).line([0, 10], [14, 10]).line([3, 7], [0, 10], [3, 13])],
  duel: ["two crossed swords", (pen) => pen().line([0, 0], [14, 14]).line([14, 0], [0, 14]).line([2, 9], [5, 12]).line([12, 9], [9, 12])],
  collection: ["three stacked cards", (pen) => pen().box(6, 0, 9, 9).box(3, 3, 9, 9).box(0, 6, 9, 9)],
  "add-friend": ["a player and a plus", (pen) => pen().line([3.2, 0], [6, 0], [7, 1], [7, 4], [6, 5], [3.2, 5], [2.2, 4], [2.2, 1], [3.2, 0])
    .line([0, 14], [0, 10], [2, 8], [7.2, 8], [9.2, 10], [9.2, 14], [0, 14]).line([12, 2], [12, 6]).line([10, 4], [14, 4])],
  report: ["a flag", (pen) => pen().line([1, 0], [1, 14]).line([1, 1], [13, 1], [9, 5], [13, 9], [1, 9])],
  pending: ["an hourglass", (pen) => pen().line([1, 0], [13, 0]).line([1, 14], [13, 14]).line([3, 0], [3, 3], [7, 7], [11, 3], [11, 0])
    .line([3, 14], [3, 11], [7, 7], [11, 11], [11, 14]).line([5, 12], [9, 12])],
  accept: ["a check mark", (pen) => pen().line([0, 7], [5, 12], [14, 2])],
  close: ["a cross", (pen) => pen().line([0, 0], [14, 14]).line([14, 0], [0, 14])],
  undo: ["an arrow turning back", (pen) => pen().line([0, 5], [10, 5], [14, 9], [14, 10], [11, 13], [4, 13]).line([4, 1], [0, 5], [4, 9])],
  previous: ["an arrow to the left", (pen) => pen().line([0, 7], [14, 7]).line([7, 0], [0, 7], [7, 14])],
  next: ["an arrow to the right", (pen) => pen().line([0, 7], [14, 7]).line([7, 0], [14, 7], [7, 14])],
  send: ["a paper plane", (pen) => pen().line([0, 0], [14, 7], [0, 14], [3, 7], [0, 0]).line([3, 7], [14, 7])],
  add: ["a plus", (pen) => pen().line([7, 0], [7, 14]).line([0, 7], [14, 7])],
  copy: ["two overlapping sheets", (pen) => pen().box(0, 0, 11, 11).box(4, 4, 11, 11)],
  refresh: ["an arrow closing a circle", (pen) => pen().ellipse(15).opening(0.6, 0.33, 0.55).line([14, 0], [14, 5], [9, 5])],
  flip: ["an arrow passing from behind a card to its front", (pen) => pen().line([3, 7], [3, 0], [11, 0], [11, 6]).line(...FLIP_CURVE, [14, 11]).line([11, 8], [14, 11], [11, 14])],
  edit: ["a pencil", (pen) => pen().line([10, 0], [14, 4], [4, 14], [0, 14], [0, 10], [10, 0]).line([8, 2], [12, 6]).fill([10, 0], [14, 4], [12, 6], [8, 2])],
  goal: ["the goals' pennant", (pen) => pen().line([2, 0], [12, 0], [12, 14], [7, 9], [2, 14], [2, 0])],
  publish: ["a globe", (pen) => pen().ellipse(15).ellipse(7).line([0, 7], [14, 7])],
  share: ["one point linked to two", (pen) => pen().line([3, 7], [11, 2]).line([3, 7], [11, 12]).box(0, 5, 5, 5).box(10, 0, 5, 5).box(10, 10, 5, 5)],
  private: ["a closed padlock", (pen) => pen().line([4, 6], [4, 2], [6, 0], [8, 0], [10, 2], [10, 6]).box(1, 6, 13, 9).line([7, 9], [7, 11])],
  delete: ["a bin", (pen) => pen().line([0, 2], [14, 2]).line([5, 2], [5, 0], [9, 0], [9, 2]).line([2, 2], [2, 14], [12, 14], [12, 2])
    .line([5.44, 5], [5.44, 11]).line([8.56, 5], [8.56, 11])],
  external: ["an arrow leaving a box", (pen) => pen().line([14, 8], [14, 13], [13, 14], [1, 14], [0, 13], [0, 1], [1, 0], [6, 0]).line([7, 7], [14, 0]).line([9, 0], [14, 0], [14, 5])],
  follow: ["the sets' four tiles, the last one a plus", (pen) => threeTiles(pen()).line([9.6, 12], [14, 12]).line([12, 9.6], [12, 14])],
  unfollow: ["the sets' four tiles, the last one a minus", (pen) => threeTiles(pen()).line([9.6, 12], [14, 12])],
  heart: ["a heart", (pen) => pen().line([7, 13], [0, 6], [0, 3], [2, 1], [5, 1], [7, 3], [9, 1], [12, 1], [14, 3], [14, 6], [7, 13])],
  message: ["a speech bubble", (pen) => pen().line([0, 0], [14, 0], [14, 10], [7, 10], [3, 14], [3, 10], [0, 10], [0, 0]).line([4, 5], [10, 5])],
  squad: ["a shield, half of it filled", (pen) => pen().line([1, 0], [13, 0], [13, 8], [7, 14], [1, 8], [1, 0]).fill([7, 0], [13, 0], [13, 8], [7, 14])],
  capsule: ["a capsule and its two bands", (pen) => pen().line([4, 0], [10, 0], [12, 2], [12, 12], [10, 14], [4, 14], [2, 12], [2, 2], [4, 0])
    .line([2, 5], [12, 5]).line([2, 9], [12, 9])],
  grade: ["a medal under its ribbon", (pen) => pen().fill([2, 0], [12, 0], [9, 5], [5, 5]).line([2, 0], [12, 0], [9, 5], [5, 5], [2, 0])
    .line([5, 5], [9, 5], [12, 8], [12, 11], [9, 14], [5, 14], [2, 11], [2, 8], [5, 5])],
  wanted: ["a magnifying glass", (pen) => pen().line([3, 0], [7, 0], [10, 3], [10, 7], [7, 10], [3, 10], [0, 7], [0, 3], [3, 0]).line([9, 9], [14, 14])],
}

const threeTiles = (pen) => pen.box(0, 0, 6, 6).box(9, 0, 6, 6).box(0, 9, 6, 6)

const drawing = (draw, name, size) => draw(() => new Pen(size)).rows(name)

// One outline per drawing rather than one run per row, so a screen between two pixel ratios shows no seam.
function outline(rows) {
  const inked = (x, y) => rows[y]?.[x] === "c"
  const edges = new Map()
  const edge = (from, to) => edges.set(`${from}`, [...(edges.get(`${from}`) ?? []), to])
  rows.forEach((row, y) => [...row].forEach((_, x) => {
    if (!inked(x, y)) return
    if (!inked(x, y - 1)) edge([x, y], [x + 1, y])
    if (!inked(x + 1, y)) edge([x + 1, y], [x + 1, y + 1])
    if (!inked(x, y + 1)) edge([x + 1, y + 1], [x, y + 1])
    if (!inked(x - 1, y)) edge([x, y + 1], [x, y])
  }))
  const take = (from, heading) => {
    const next = edges.get(`${from}`)
    const turn = heading ? next.findIndex(([x, y]) => x === from[0] - heading[1] && y === from[1] + heading[0]) : 0
    const [to] = next.splice(Math.max(turn, 0), 1)
    if (next.length === 0) edges.delete(`${from}`)
    return to
  }
  let path = ""
  while (edges.size > 0) {
    const start = [...edges.keys()][0].split(",").map(Number)
    let [from, to] = [start, take(start)]
    path += `M${start.join(" ")}`
    while (`${to}` !== `${start}`) {
      const heading = [to[0] - from[0], to[1] - from[1]]
      const next = take(to, heading)
      if (next[0] - to[0] !== heading[0]) path += heading[0] === 0 ? `V${to[1]}` : `H${to[0]}`
      ;[from, to] = [to, next]
    }
    path += "z"
  }
  return path
}

export function actionIcons() {
  const files = new Map()
  const descriptions = {}
  for (const [name, [look, draw]] of Object.entries(ACTIONS)) {
    for (const [label, size] of Object.entries(ACTION_ICON_SIZES)) {
      const file = `action-${name}-${label}.svg`
      files.set(file, `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${size} ${size}" width="${size}" height="${size}"><path fill="currentColor" d="${outline(drawing(draw, name, size))}"/></svg>\n`)
      descriptions[file] = `Button icon, ${name.replace("-", " ")}: ${look}, ${size} × ${size} (text colour)`
    }
  }
  return { files, descriptions }
}
