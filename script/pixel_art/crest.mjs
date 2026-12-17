// The squad crest's pieces: six shield shapes and six patterns on a 16 × 18 grid,
// and eight heraldic charges drawn at twice that resolution so they keep their
// detail while fitting inside every shape. The round and the square fill a
// 16 × 16 square in the middle of the grid; the shield, the banner, the hexagon
// and the diamond take its full height, which balances their weight against the
// others. The names are those of
// Game::Squads::Crest; a Ruby test fails when a file is missing for one.
//
// A shape file holds its edge (fixed outline colour) and its body (currentColor,
// the first colour); a pattern file holds the cells of the second colour inside
// one shape's body; an icon file holds the charge alone. CrestComponent stacks
// them and sets each colour on the wrapping group.
const WIDTH = 16
const HEIGHT = 18
const SQUARE_TOP = (HEIGHT - WIDTH) / 2
const FINE = 2
const VIEW_WIDTH = WIDTH * FINE
const VIEW_HEIGHT = HEIGHT * FINE
const OUTLINE = "#06090d"

const centred = (x) => x + 0.5 - WIDTH / 2

const inSquare = (test) => (x, y) => {
  const row = y - SQUARE_TOP
  return row >= 0 && row < WIDTH && test(x, row)
}

const SHAPES = {
  shield: (x, y) => (y <= 10 ? true : Math.abs(centred(x)) <= (WIDTH - 2 * (y - 10)) / 2),
  round: inSquare((x, y) => (centred(x) / 8) ** 2 + (centred(y) / 8) ** 2 <= 1),
  hexagon: (x, y) => Math.abs(centred(x)) <= Math.min(8, (8 * (y + 0.5)) / 4, (8 * (HEIGHT - y - 0.5)) / 4),
  diamond: (x, y) => Math.abs(centred(x)) <= Math.min(8, 9.5 * (1 - Math.abs(y + 0.5 - HEIGHT / 2) / 9)),
  banner: (x, y) => Math.abs(centred(x)) <= 7.5 && (y < 15 || Math.abs(centred(x)) >= (y - 14) * 1.5),
  square: inSquare((x, y) => Math.min(x, WIDTH - 1 - x) + Math.min(y, WIDTH - 1 - y) >= 2),
}

const DOT_LINES = [2, 6, 9, 13]
const DOT_GAPS = [4, 11]

const odd = (n) => ((n % 2) + 2) % 2 === 1

const PATTERNS = {
  plain: () => false,
  stripes: (x) => odd((x - 1) >> 1),
  chevron: (x, y) => odd((y + Math.round(Math.abs(x - 7.5))) >> 1),
  checks: (x, y) => odd(((x - 1) >> 1) + ((y - 1) >> 1)),
  dots: (x, y) => (DOT_LINES.includes(x) && DOT_LINES.includes(y)) || (DOT_GAPS.includes(x) && DOT_GAPS.includes(y)),
  diagonal: (x, y) => (((x + y) % 6) + 6) % 6 < 3,
}

const ICONS = {
  fleur: ["......##......", ".....####.....", ".....####.....", "....######....", "....######....", ".##..####..##.", "####..##..####", "#..#.####.#..#", "#..########..#", "....######....", "......##......", ".....####.....", "....##..##....", ".............."],
  eagle: [".....###......", "...######.....", "#.....##.....#", "##....##....##", "###..####..###", "####.####.####", "##############", ".############.", "..##.####.##..", ".....####.....", "....######....", "...##.##.##...", "..##..##..##..", ".............."],
  stag: ["#..#......#..#", "#..#......#..#", "##.#......#.##", ".###......###.", "..##......##..", "..###....###..", "...##....##...", "#..########..#", ".##.######.##.", "....######....", "....######....", ".....####.....", ".....####.....", "......##......"],
  tower: ["##..##..##..##", "##############", "##############", ".############.", ".############.", ".#####..#####.", ".#####..#####.", ".#####..#####.", ".############.", ".############.", ".#####..#####.", ".####....####.", ".####....####.", ".####....####."],
  crown: ["#.....##.....#", "#.....##.....#", "##...####...##", "###.######.###", "##############", "##############", "#.##.####.##.#", "##############"],
  cross: ["...########...", "....######....", "....######....", "#....####....#", "###..####..###", "##############", "##############", "##############", "##############", "###..####..###", "#....####....#", "....######....", "....######....", "...########..."],
  swords: ["##..........##", "###........###", ".###......###.", "..###....###..", "...###..###...", "....######....", ".....####.....", "..##.####.##..", "..##########..", "...###..###...", "..##########..", ".###.####.###.", ".##........##.", ".............."],
  star: ["..............", "......##......", "......##......", "......##......", ".....####.....", "##############", ".############.", "...########...", "....######....", "....######....", "...########...", "...###..###...", "...#......#...", ".............."],
}

const cells = (test, width = WIDTH, height = HEIGHT) => {
  const found = []
  for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) if (test(x, y)) found.push([x, y])
  return found
}

const runs = (list, scale) => {
  const rows = new Map()
  for (const [x, y] of list) rows.set(y, [...(rows.get(y) ?? []), x])
  return [...rows.entries()].flatMap(([y, xs]) => {
    const out = []
    let start = xs[0]
    xs.forEach((x, index) => {
      if (xs[index + 1] === x + 1) return
      out.push(`M${start * scale} ${y * scale}h${(x - start + 1) * scale}v${scale}h-${(x - start + 1) * scale}z`)
      start = xs[index + 1]
    })
    return out
  }).join("")
}

const path = (fill, list, scale = FINE) => (list.length === 0 ? "" : `<path fill="${fill}" d="${runs(list, scale)}"/>`)

const svg = (body) =>
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${VIEW_WIDTH} ${VIEW_HEIGHT}" width="${VIEW_WIDTH}" height="${VIEW_HEIGHT}" shape-rendering="crispEdges">${body}</svg>\n`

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
  const left = (VIEW_WIDTH - grid[0].length) / 2
  const top = Math.floor((VIEW_HEIGHT - grid.length) / 2)
  return cells((x, y) => grid[y - top]?.[x - left] === "#", VIEW_WIDTH, VIEW_HEIGHT)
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
      const covered = body.filter(([x, y]) => test(x, y - SQUARE_TOP))
      files.set(`crest-pattern-${name}-${pattern}.svg`, svg(path("currentColor", covered)))
      descriptions[`crest-pattern-${name}-${pattern}.svg`] = `Squad crest pattern, ${pattern} on the ${name} shape: the cells of the second colour, ${WIDTH} × ${HEIGHT}`
    }
  }
  for (const [name, grid] of Object.entries(ICONS)) {
    files.set(`crest-icon-${name}.svg`, svg(path("currentColor", iconCells(grid), 1)))
    descriptions[`crest-icon-${name}.svg`] = `Squad crest icon, ${name}: a heraldic charge drawn on the crest's ${VIEW_WIDTH} × ${VIEW_HEIGHT} fine grid, centred`
  }
  return { files, descriptions }
}
