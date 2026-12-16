// The squad crest's pieces, on a 16 × 18 grid: six shield shapes, six patterns
// that split a shape between two colours, and eight pixel icons. The names are
// those of Game::Squads::Crest; a Ruby test fails when a file is missing for one.
//
// A shape file holds its edge (fixed outline colour) and its body (currentColor,
// the first colour); a pattern file holds the cells of the second colour inside
// one shape's body; an icon file holds its dark backing and its light drawing.
// CrestComponent stacks them and sets each colour on the wrapping group.
const WIDTH = 16
const HEIGHT = 18
const OUTLINE = "#06090d"
const ICON_LEFT = 4
const ICON_TOP = 5

const centred = (x) => x + 0.5 - WIDTH / 2

const SHAPES = {
  shield: (x, y) => (y <= 10 ? true : Math.abs(centred(x)) <= (WIDTH - 2 * (y - 10)) / 2),
  round: (x, y) => (centred(x) / 8) ** 2 + ((y + 0.5 - HEIGHT / 2) / 9) ** 2 <= 1,
  hexagon: (x, y) => Math.abs(centred(x)) <= Math.min(8, (8 * (y + 0.5)) / 4, (8 * (HEIGHT - y - 0.5)) / 4),
  diamond: (x, y) => Math.abs(centred(x)) <= 8 * (1 - Math.abs(y + 0.5 - HEIGHT / 2) / 9),
  banner: (x, y) => Math.abs(centred(x)) <= 7.5 && (y < 13 || Math.abs(centred(x)) >= (y - 12) * 1.5),
  square: (x, y) => !((x === 0 || x === WIDTH - 1) && (y === 0 || y === HEIGHT - 1)),
}

const PATTERNS = {
  plain: () => false,
  stripes: (x) => (x >> 1) % 2 === 1,
  chevron: (x, y) => ((y + Math.round(Math.abs(x - 7.5))) >> 1) % 2 === 1,
  checks: (x, y) => ((x >> 1) + (y >> 1)) % 2 === 1,
  dots: (x, y) => (x % 4 === 1 && y % 4 === 1) || (x % 4 === 3 && y % 4 === 3),
  diagonal: (x, y) => (x + y) % 6 < 3,
}

const ICONS = {
  star: ["...##...", "...##...", "########", ".######.", "..####..", "..####..", ".##..##.", ".#....#."],
  sword: ["......##", ".....###", "....###.", "...###..", ".#.##...", ".###....", ".##.....", "##......"],
  crown: ["........", "#..##..#", "##.##.##", "########", "########", "########", ".######.", "........"],
  skull: [".######.", "########", "##.##.##", "##.##.##", "########", "..####..", "..#..#..", "..####.."],
  flame: ["...#....", "...##...", "..###.#.", ".######.", ".######.", "########", "########", ".######."],
  bolt: ["....###.", "...###..", "..###...", ".######.", "...###..", "..###...", ".###....", ".##....."],
  tower: ["#.#..#.#", "########", ".######.", ".##..##.", ".######.", ".##..##.", ".######.", "########"],
  paw: [".#....#.", "###..###", "###..###", ".#.##.#.", "...##...", ".######.", "########", ".##..##."],
}

const cells = (test) => {
  const found = []
  for (let y = 0; y < HEIGHT; y++) for (let x = 0; x < WIDTH; x++) if (test(x, y)) found.push([x, y])
  return found
}

const runs = (list) => {
  const rows = new Map()
  for (const [x, y] of list) rows.set(y, [...(rows.get(y) ?? []), x])
  return [...rows.entries()].flatMap(([y, xs]) => {
    const out = []
    let start = xs[0]
    xs.forEach((x, index) => {
      if (xs[index + 1] === x + 1) return
      out.push(`M${start} ${y}h${x - start + 1}v1h-${x - start + 1}z`)
      start = xs[index + 1]
    })
    return out
  }).join("")
}

const path = (fill, list) => (list.length === 0 ? "" : `<path fill="${fill}" d="${runs(list)}"/>`)

const svg = (body) =>
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${WIDTH} ${HEIGHT}" width="${WIDTH * 2}" height="${HEIGHT * 2}" shape-rendering="crispEdges">${body}</svg>\n`

function shapeCells(name) {
  const inside = SHAPES[name]
  const isIn = (x, y) => x >= 0 && y >= 0 && x < WIDTH && y < HEIGHT && inside(x, y)
  const all = cells(isIn)
  const edge = all.filter(([x, y]) => ![[1, 0], [-1, 0], [0, 1], [0, -1]].every(([dx, dy]) => isIn(x + dx, y + dy)))
  const key = ([x, y]) => `${x},${y}`
  const edgeKeys = new Set(edge.map(key))
  return { edge, body: all.filter((cell) => !edgeKeys.has(key(cell))) }
}

function iconCells(grid) {
  const lit = new Set()
  grid.forEach((row, y) => [...row].forEach((ch, x) => { if (ch === "#") lit.add(`${x + ICON_LEFT},${y + ICON_TOP}`) }))
  const around = new Set()
  for (const key of lit) {
    const [x, y] = key.split(",").map(Number)
    for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) around.add(`${x + dx},${y + dy}`)
  }
  const list = (set) => cells((x, y) => set.has(`${x},${y}`))
  return { backing: list(around), drawing: list(lit) }
}

export function crestPieces() {
  const files = new Map()
  const descriptions = {}
  for (const name of Object.keys(SHAPES)) {
    const { edge, body } = shapeCells(name)
    files.set(`crest-shape-${name}.svg`, svg(path(OUTLINE, edge) + path("currentColor", body)))
    descriptions[`crest-shape-${name}.svg`] = `Squad crest shape, ${name}: outline and body in the first colour, ${WIDTH} × ${HEIGHT}`
    for (const [pattern, test] of Object.entries(PATTERNS)) {
      if (pattern === "plain") continue
      const covered = body.filter(([x, y]) => test(x, y))
      files.set(`crest-pattern-${name}-${pattern}.svg`, svg(path("currentColor", covered)))
      descriptions[`crest-pattern-${name}-${pattern}.svg`] = `Squad crest pattern, ${pattern} on the ${name} shape: the cells of the second colour, ${WIDTH} × ${HEIGHT}`
    }
  }
  for (const [name, grid] of Object.entries(ICONS)) {
    const { backing, drawing } = iconCells(grid)
    files.set(`crest-icon-${name}.svg`, svg(path(OUTLINE, backing) + path("currentColor", drawing)))
    descriptions[`crest-icon-${name}.svg`] = `Squad crest icon, ${name}: a dark backing and the drawing, centred on the ${WIDTH} × ${HEIGHT} crest`
  }
  return { files, descriptions }
}
