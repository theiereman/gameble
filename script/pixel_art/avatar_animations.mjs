// The avatars in motion, for the players who show the VIP badge: each avatar
// of export.mjs gets a short loop in its own theme. A frame is the still
// drawing with patches over it; a patch row uses the avatar's own legend in
// lower case, the prop colours below in upper case and "." for a pixel left
// as it is.
const SIZE = 16
const SYMBOLS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"

// Prop colours shared by every avatar (upper case); lower case is the avatar's own legend.
const PROP_COLOURS = {
  W: "#ffffff", F: "#f4f1e8", H: "#dfe6ec", M: "#8f98a0", S: "#4d5866", G: "#f4c542", Y: "#fff3c4", D: "#8f5e0a",
  P: "#d8c49a", Q: "#b89a66", R: "#e05a4f", B: "#66c0f4", U: "#2a6f9a", L: "#a4d007", V: "#3f6b1e", T: "#c0704a",
  C: "#8a4a2a", I: "#e09a70", O: "#b5e2ff", K: "#b2f7d4", X: "#ff6fae", A: "#ffcfeb", J: "#5c3a1e", E: "#ff5a6a", N: "#8a2a24",
}

const patch = (x, y, ...rows) => ({ x, y, rows })
const column = (x, y, height, row) => Array.from({ length: height }, (_, i) => patch(x, y + i, row))

const MAP_ROWS = ["PPPPPQPPPPPP", "fUUPPQPQPPPf", "PUPPPQPPQQPP", "PPPPUQPPPPQP", "PPPPPQPPPPPP"]
const mapAt = (top) => MAP_ROWS.slice(0, 16 - top).map((row, i) => patch(2, top + i, row))
const mapLow = mapAt(14)
const mapHalf = mapAt(13)
const mapUp = mapAt(11)
const routeDot = [patch(9, 12, "R"), patch(10, 13, "R"), patch(11, 13, "R"), patch(12, 14, "R")]
const eyesOnMap = [patch(5, 6, "f"), patch(10, 6, "f"), patch(5, 7, "e"), patch(10, 7, "e")]

const pot = [patch(10, 13, "IIIII"), patch(10, 14, "fTTTf"), patch(10, 15, "CTTTC"), ...column(12, 9, 4, "V"), patch(11, 11, "L"), patch(13, 10, "L")]

const flower = [...pot, patch(12, 7, "F"), patch(11, 8, "FGF")]
const wingsOpen = (x, y) => [...flower, patch(x, y, "BB")]
const wingsShut = (x, y) => [...flower, patch(x, y, "B")]

const torch = [patch(11, 13, "BU"), patch(11, 14, "ff"), patch(11, 15, "BU"), patch(12, 12, "M"), patch(13, 11, "H")]
const flameShort = [...torch, patch(14, 10, "B"), patch(14, 9, "O"), patch(15, 9, "G")]
const flameLong = [...torch, patch(14, 10, "W"), patch(15, 10, "O"), patch(15, 9, "G"), patch(15, 8, "Y")]

const hairline = patch(2, 4, "rrrrffffrrrr")
// Round lenses: a frame arc above and below each one, in every position.
const gogglesAt = (y) => [patch(2, y, "ggllggggllgg"), ...[4, 10].flatMap((x) => [patch(x, y - 1, "gg"), patch(x, y + 1, "gg")])]
const gogglesUp = gogglesAt(4)
const gogglesHalf = [hairline, ...gogglesAt(5)]
const gogglesDown = [hairline, ...gogglesAt(6)]

const liveDot = [patch(13, 0, "EE"), patch(13, 1, "EE")]
const talk = [patch(7, 8, "ee")]

const cup = [patch(10, 13, "FJJF"), patch(10, 14, "FFFFF"), patch(11, 15, "FF")]

const pan = [patch(0, 12, "SMMMM"), patch(1, 13, "SHSS"), patch(1, 14, "SHSS"), patch(1, 15, "SSSS")]

// An open book held at the chest: two bulging pages, a gutter, the cover showing under them, a thumb on each page.
const LEFT_PAGE = { a: ["FMMMF", "fMMFF"], b: ["FMMFF", "fMMMF"] }
const RIGHT_PAGE = { a: ["FMMFF", "FMMMf"], b: ["FMMMF", "FMFFf"] }
const book = (left, right) => [
  patch(1, 12, `J${LEFT_PAGE[left][0]}QQ${RIGHT_PAGE[right][0]}J`), patch(1, 13, "JFFFFFQQFFFFFJ"),
  patch(1, 14, `J${LEFT_PAGE[left][1]}QQ${RIGHT_PAGE[right][1]}J`), patch(1, 15, "JJJJJJJJJJJJJJ"),
]
const leftTop = patch(3, 11, "FFFF")
const rightTop = patch(9, 11, "FFFF")
const openBook = (pages) => [...book(pages, pages), leftTop, rightTop]
// A whole leaf turns from the right page to the left one, hinged on the gutter: it lifts (casting a
// shadow on the page under it), stands edge-on in the gutter, then comes down on the left.
const leafRising = [patch(12, 9, "F"), patch(10, 10, "FFF"), patch(9, 11, "FFFF"), patch(9, 12, "FFFF"), patch(9, 13, "FFFQ"), patch(9, 14, "FQQ")]
const leafStanding = column(7, 10, 5, "QF")
const leafLanding = [patch(3, 9, "F"), patch(3, 10, "FFF"), patch(3, 11, "FFFF"), patch(3, 12, "FFFF"), patch(3, 13, "QFFF"), patch(4, 14, "QQF")]
const turnPage = (from, to) => [
  [150, [...book(from, to), leftTop, ...leafRising]],
  [150, [...book(from, to), leftTop, rightTop, ...leafStanding]],
  [150, [...book(from, to), rightTop, ...leafLanding]],
]

// A hand of cards fanned in an arch: each card shows a two-pixel strip with its rarity pip.
const fanClosed = [...column(7, 13, 3, "SF"), patch(8, 14, "G")]
const fanHalf = [patch(7, 11, "SF"), ...column(5, 12, 4, "SFSFSF"), patch(6, 13, "B"), patch(8, 12, "G"), patch(10, 13, "L")]
const fan = [patch(7, 10, "SF"), patch(5, 11, "SFSFSF"), ...column(3, 12, 4, "SFSFSFSFSFF"), patch(4, 13, "R"), patch(6, 12, "B"), patch(8, 11, "G"), patch(10, 12, "L"), patch(12, 13, "X")]
const coin = (y) => [patch(13, 12, "ff"), patch(13, y, "GG"), patch(13, y + 1, "GD")]
const eyesToCoin = [patch(5, 6, "fe"), patch(10, 6, "fe")]
const coinEdge = (y) => [patch(13, 12, "ff"), patch(13, y, "Y"), patch(13, y + 1, "G")]

const owlHalf = [patch(2, 5, "bbb"), patch(11, 5, "bbb")]
const owlClosed = [...owlHalf, patch(2, 6, "ddd"), patch(11, 6, "ddd"), patch(2, 7, "bbb"), patch(11, 7, "bbb")]

const earTwitch = [patch(13, 1, "k"), patch(12, 2, "kd")]

const squash = [patch(6, 2, "kkkk"), patch(5, 3, "k....k"), patch(5, 4, "b")]

// A tall sword in the foreground, two pixels wide and without an outline; its grip runs off the frame.
const SWORD_ROWS = [[12, "H"], ...Array.from({ length: 11 }, () => [12, "HM"]), [10, "DGGGGD"], [12, "JJ"], [11, "MHHM"], [12, "JJ"]]
const swordAt = (drop) => SWORD_ROWS.slice(0, 16 - drop).map(([x, row], i) => patch(x, i + drop, row))
const visor = (colour) => [patch(6, 6, `${colour}..${colour}`)]
const tongue = [patch(7, 9, "pp")]
const whiskersUp = [patch(0, 7, "w"), patch(0, 8, "k"), patch(15, 7, "w"), patch(15, 8, "k")]
const screenBright = column(5, 5, 2, "KK..KK")
const grilleTalking = [patch(4, 9, "msmssmsm")]
const antennaOff = patch(7, 0, "N")

// Each frame: [milliseconds, patches drawn over the still avatar].
const FRAMES = {
  default: [[1500, []], [600, [patch(4, 5, "eehheehh")]], [300, []], [600, [patch(4, 5, "hheehhee")]], [800, []], [150, [patch(4, 5, "hhhhhhhh")]]],
  cartographer: [
    [1600, mapLow], [150, [...mapLow, patch(5, 6, "f"), patch(10, 6, "f")]], [700, mapLow], [140, mapHalf],
    ...routeDot.map((dot) => [900, [...mapUp, ...eyesOnMap, dot]]),
    [700, [...mapUp, routeDot[3]]], [140, mapHalf],
  ],
  botanist: [
    [1400, flower], [160, wingsOpen(14, 2)], [160, wingsShut(14, 3)], [160, wingsOpen(13, 4)], [160, wingsShut(13, 5)],
    [500, wingsOpen(12, 6)], [300, wingsShut(12, 6)], [500, wingsOpen(12, 6)], [300, wingsShut(12, 6)], [500, wingsOpen(12, 6)],
    [160, wingsShut(13, 5)], [160, wingsOpen(14, 4)], [160, wingsShut(14, 2)],
    [900, flower], [150, [...flower, patch(6, 6, "f"), patch(9, 6, "f")]], [500, flower],
  ],
  mechanic: [
    [2000, torch], [150, [...torch, patch(5, 6, "f"), patch(10, 6, "f")]], [500, torch], [100, [...torch, patch(14, 10, "Y")]],
    ...Array.from({ length: 6 }, () => [[120, flameShort], [120, flameLong]]).flat(),
  ],
  pilot: [
    [1800, gogglesUp], [150, [...gogglesUp, patch(5, 6, "f"), patch(10, 6, "f")]], [600, gogglesUp], [140, gogglesHalf],
    [900, gogglesDown], [140, [...gogglesDown, patch(4, 6, "W"), patch(10, 6, "W")]], [140, [...gogglesDown, patch(5, 6, "W"), patch(11, 6, "W")]], [1100, gogglesDown],
    [140, gogglesHalf],
  ],
  streamer: [[500, liveDot], [150, [...liveDot, ...talk]], [150, liveDot], [150, [...liveDot, ...talk]], [550, liveDot], [500, []], [150, talk], [150, []], [150, talk], [700, []]],
  elder: [
    [500, [...cup, patch(11, 12, "w"), patch(12, 11, "w")]], [500, [...cup, patch(12, 12, "w"), patch(11, 11, "w"), patch(12, 10, "w")]], [500, [...cup, patch(12, 11, "w"), patch(11, 10, "w")]],
    [900, cup], [150, [...cup, patch(5, 6, "f"), patch(10, 6, "f")]], [600, cup],
  ],
  astronaut: [
    [700, [patch(1, 1, "W"), patch(14, 1, "M"), patch(15, 3, "W")]], [700, [patch(1, 1, "M"), patch(14, 1, "W"), patch(0, 7, "M"), patch(3, 14, "b")]],
    [700, [patch(14, 1, "W"), patch(0, 7, "W"), patch(15, 3, "M")]], [700, [patch(1, 1, "M"), patch(0, 7, "M"), patch(15, 3, "W"), patch(3, 14, "b")]],
  ],
  punk: [
    [1700, []], [300, [patch(7, 8, "XX")]], [350, [patch(7, 8, "XX"), patch(7, 9, "XX")]], [700, [patch(7, 8, "AXX"), patch(7, 9, "XXX"), patch(7, 10, "XXX")]],
    [110, [patch(6, 7, "X"), patch(10, 9, "X"), patch(8, 11, "A")]], [900, []], [140, [patch(5, 6, "f"), patch(10, 6, "f")]], [500, []],
  ],
  chef: [
    [450, [...pan, patch(1, 11, "F"), patch(2, 10, "F")]], [450, [...pan, patch(1, 10, "F"), patch(2, 9, "F"), patch(1, 8, "F")]], [450, [...pan, patch(2, 9, "F"), patch(1, 8, "F")]],
    [700, pan], [150, [...pan, patch(5, 6, "f"), patch(10, 6, "f")]], [300, pan],
  ],
  robot: [
    [700, []], [700, [antennaOff, patch(6, 13, "s")]], [700, [patch(7, 13, "s")]],
    [200, [...screenBright, ...grilleTalking, antennaOff]], [200, [...screenBright, antennaOff]], [200, [...screenBright, ...grilleTalking, antennaOff, patch(9, 13, "s")]],
    [200, [...screenBright, patch(9, 13, "s")]], [200, [...screenBright, ...grilleTalking, patch(9, 13, "s")]],
    [500, [antennaOff]], [140, [patch(5, 5, "ee..ee"), antennaOff]], [500, []],
  ],
  cat: [
    [1500, []], [110, earTwitch], [110, []], [110, earTwitch], [900, []], [500, [patch(3, 6, "dd"), patch(11, 6, "dd")]], [700, []],
    [900, tongue], [120, [...tongue, ...whiskersUp]], [120, tongue], [120, [...tongue, ...whiskersUp]], [300, tongue], [800, []],
  ],
  alien: [
    [900, [patch(5, 0, "W"), patch(10, 0, "d")]], [900, [patch(5, 0, "d"), patch(10, 0, "W")]],
    [140, [patch(3, 5, "gg"), patch(3, 6, "dd")]], [140, [patch(6, 5, "gggg"), patch(6, 6, "dddd")]], [140, [patch(11, 5, "gg"), patch(11, 6, "dd")]],
    [900, [patch(5, 0, "W"), patch(10, 0, "d")]], [900, [patch(5, 0, "d"), patch(10, 0, "W")]], [600, []],
  ],
  slime: [
    [1500, []], [170, squash], [170, []], [170, squash], [1100, []],
    [260, [patch(10, 13, "l")]], [260, [patch(10, 12, "l")]], [260, [patch(11, 11, "l")]], [600, []], [150, [patch(4, 7, "b"), patch(11, 7, "b")]], [500, []],
  ],
  owl: [
    [1400, [patch(7, 1, "W")]], [700, [patch(2, 6, "eyy"), patch(11, 6, "eyy")]], [300, [patch(7, 1, "M")]], [700, [patch(2, 6, "yye"), patch(11, 6, "yye"), patch(7, 1, "W")]],
    [900, []], [130, owlHalf], [260, [...owlClosed, patch(7, 1, "M")]], [130, owlHalf], [1000, [patch(7, 1, "W")]],
  ],
  executive: [
    [1500, coin(10)], [150, [...coin(10), patch(5, 6, "f"), patch(10, 6, "f")]], [400, coin(10)],
    [100, [...coinEdge(8), ...eyesToCoin]], [100, [...coin(6), ...eyesToCoin]],
    [120, [...coinEdge(4), ...eyesToCoin]], [160, [...coin(3), ...eyesToCoin]], [120, [...coinEdge(4), ...eyesToCoin]],
    [100, [...coin(6), ...eyesToCoin]], [100, [...coinEdge(8), ...eyesToCoin]], [350, [...coin(10), ...eyesToCoin]], [600, coin(10)],
  ],
  "grand-master": [
    [1800, []], [90, [patch(5, 2, "Y"), patch(5, 4, "Y")]], [90, [patch(6, 2, "YY"), patch(6, 4, "YY")]], [90, [patch(8, 2, "YY"), patch(8, 4, "YY")]], [90, [patch(10, 2, "Y"), patch(10, 4, "Y")]],
    [700, []], [160, [patch(3, 1, "Y")]], [160, [patch(3, 0, "Y"), patch(2, 1, "YWY"), patch(3, 2, "Y")]], [160, [patch(3, 1, "Y")]], [900, []],
    [150, [patch(6, 7, "f"), patch(9, 7, "f")]], [400, []],
  ],
  guardian: [
    [1500, visor("B")], ...[11, 7, 3].map((drop) => [90, [...visor("B"), ...swordAt(drop)]]), [800, [...visor("B"), ...swordAt(0)]],
    ...[10, 7, 4, 1].map((y) => [80, [...visor("B"), ...swordAt(0), patch(12, y, "WW")]]), [1300, [...visor("B"), ...swordAt(0)]],
    ...[3, 7, 11].map((drop) => [90, [...visor("B"), ...swordAt(drop)]]), [300, visor("B")], [150, []], [400, visor("B")],
  ],
  oracle: [
    [1400, []], [300, [patch(7, 3, "ll"), patch(7, 4, "lj"), patch(2, 4, "j")]], [500, [patch(7, 3, "Wl"), patch(7, 4, "ll"), patch(6, 7, "l..l"), patch(2, 3, "l"), patch(13, 4, "j")]],
    [300, [patch(7, 3, "ll"), patch(7, 4, "lj"), patch(6, 7, "l..l"), patch(3, 2, "j"), patch(13, 3, "l")]], [300, [patch(12, 2, "j")]], [1200, []],
    [150, [patch(6, 7, "e..e")]], [500, []],
  ],
  archivist: [
    [1500, openBook("a")], ...turnPage("a", "b"), [1300, openBook("b")], [140, [...openBook("b"), patch(6, 7, "W"), patch(9, 7, "W")]], [700, openBook("b")],
    [150, [...openBook("b"), patch(5, 7, "n"), patch(10, 7, "n")]], [500, openBook("b")], ...turnPage("b", "a"),
  ],
  novice: [
    [1300, []], [110, fanClosed], [110, fanHalf], [1100, fan], [140, [...fan, patch(8, 11, "Y")]], [900, fan],
    [150, [...fan, patch(6, 7, "e..e")]], [600, fan], [110, fanHalf], [110, fanClosed],
  ],
}

const LOOKS = {
  default: "looks around and blinks",
  cartographer: "raises the map now and then to read a route on it",
  botanist: "holds a potted flower, a butterfly lands on it",
  mechanic: "lights a blowtorch now and then",
  pilot: "pulls the goggles down over the eyes",
  streamer: "a red live light blinks and the mouth talks",
  elder: "a cup of tea steams",
  astronaut: "stars twinkle around the helmet",
  punk: "blows a bubble of gum until it bursts",
  chef: "a saucepan steams",
  robot: "the antenna blinks and the grille moves as it talks",
  cat: "twitches an ear and sticks its tongue out",
  alien: "the antennae pulse and the eyes blink one after another",
  slime: "bounces gently, a bubble rises",
  owl: "looks left, then right, then dozes off",
  executive: "flips a coin and follows it with the eyes",
  "grand-master": "a glint runs along the crown",
  guardian: "draws a sword whose blade glints",
  oracle: "the gem lights up, then the eyes",
  archivist: "turns the pages of a book",
  novice: "draws a fan of cards",
}

export const AVATAR_ANIMATIONS = Object.fromEntries(Object.entries(FRAMES).map(([key, frames]) => [key, { look: LOOKS[key], frames }]))

function changedPixels(name, { grid, legend }, patches) {
  const pixels = new Map()
  for (const { x, y, rows } of patches) {
    rows.forEach((row, dy) => [...row].forEach((symbol, dx) => {
      if (symbol === ".") return
      const colour = legend[symbol] ?? PROP_COLOURS[symbol]
      if (!colour) throw new Error(`${name}: no colour for "${symbol}"`)
      if (x + dx >= SIZE || y + dy >= SIZE) throw new Error(`${name}: a patch leaves the grid at ${x + dx},${y + dy}`)
      const at = (y + dy) * SIZE + x + dx
      if (colour === legend[grid[y + dy][x + dx]]) pixels.delete(at)
      else pixels.set(at, colour)
    }))
  }
  return pixels
}

function overlayOf(pixels) {
  const colours = [...new Set(pixels.values())].sort()
  if (colours.length > SYMBOLS.length) throw new Error(`a frame uses ${colours.length} colours, more than ${SYMBOLS.length}`)
  const grid = Array.from({ length: SIZE }, (_, y) => Array.from({ length: SIZE }, (_, x) =>
    pixels.has(y * SIZE + x) ? SYMBOLS[colours.indexOf(pixels.get(y * SIZE + x))] : ".").join(""))
  return { grid, legend: Object.fromEntries(colours.map((colour, i) => [SYMBOLS[i], colour])) }
}

const SHOWN = 1
const HIDDEN = 0

function visibilitySteps(spans, total) {
  const steps = [[0, spans[0][0] === 0 ? SHOWN : HIDDEN]]
  for (const [from, to] of spans) {
    if (from > 0) steps.push([from, SHOWN])
    if (to < total) steps.push([to, HIDDEN])
  }
  const keyTimes = steps.map(([ms]) => Number((ms / total).toFixed(4)))
  if (keyTimes.some((time, i) => i > 0 && time <= keyTimes[i - 1])) throw new Error("two steps of a loop fall on the same moment")
  return { values: steps.map(([, value]) => value), keyTimes }
}

// The loop of one avatar: its length, and one overlay per distinct frame with
// the moments it shows and hides, as fractions of the loop.
export function avatarOverlays(name, icon, frames) {
  const total = frames.reduce((sum, [ms]) => sum + ms, 0)
  const shown = new Map()
  let elapsed = 0
  for (const [ms, patches] of frames) {
    const pixels = changedPixels(name, icon, patches)
    if (pixels.size > 0) {
      const overlay = overlayOf(pixels)
      const key = JSON.stringify(overlay)
      if (!shown.has(key)) shown.set(key, { ...overlay, spans: [] })
      const spans = shown.get(key).spans
      if (spans.at(-1)?.[1] === elapsed) spans.at(-1)[1] = elapsed + ms
      else spans.push([elapsed, elapsed + ms])
    }
    elapsed += ms
  }
  return { seconds: total / 1000, overlays: [...shown.values()].map(({ spans, ...overlay }) => ({ ...overlay, ...visibilitySteps(spans, total) })) }
}
