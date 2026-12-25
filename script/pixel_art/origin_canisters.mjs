// The canister of each special origin: the standard body with its label band
// in the origin's colour and an emblem in the window instead of the gold G,
// which an origin without an emblem of its own keeps.
// An emblem is a 17 × 17 character grid, one art pixel per cell, "." being
// transparent; its palette maps each character to a colour.

export const EMBLEM_SIZE = 17

const SUN = [
  "........b........",
  ".b......b......b.",
  "..b...........b..",
  ".......ooo.......",
  ".....oohhhoo.....",
  "....ohhhhbhho....",
  "....ohwbbbblo....",
  "...ohhbbbbbblo...",
  "bb.ohbbbbbbllo.ll",
  "...ohbbbbllllo...",
  "....obbbllllo....",
  "....olllllllo....",
  ".....oollloo.....",
  ".......ooo.......",
  "..b...........l..",
  ".b......l......l.",
  "........l........",
]

const CUP = [
  "....ooooooooo....",
  ".ooohhhhhhhhhooo.",
  "ohhhbbbbbbbbbhhho",
  "ohoohwbbbbbbloolo",
  "ohoohbbbbbbbloolo",
  "ohoohbbbbbbbloolo",
  "olllbbbbbbbbblllo",
  ".oooohbbbbbloooo.",
  ".....ohbbblo.....",
  "......ohblo......",
  "......ohblo......",
  "......ohblo......",
  "....oohbbbloo....",
  "...ohhhhhhhhho...",
  "...ohbbbbbbblo...",
  "...olllllllllo...",
  "....ooooooooo....",
]

const BLADES = [
  "hlo...........olh",
  "ohlo.........olho",
  ".ohlo.......olho.",
  "..ohlo.....olho..",
  "...ohlo...olho...",
  "....ohlo.olho....",
  ".....ohlolho.....",
  "......ohlho......",
  "......olhlo......",
  ".....olhohlo.....",
  "..g.olho.ohlo.g..",
  "...g.ho...oh.g...",
  "....g.......g....",
  "...k.g.....g.k...",
  "..k...g...g...k..",
  ".w.............w.",
  ".................",
]

const CHECKER = [
  "ooooooooooooooooo",
  ...Array(7).fill("opppppppossssssso"),
  "ooooooooooooooooo",
  ...Array(7).fill("osssssssopppppppo"),
  "ooooooooooooooooo",
]

const TOWER = [
  "..ooo..ooo..ooo..",
  "..opo..opo..opo..",
  "..opo..opo..opo..",
  "..opoooopoooopo..",
  "..oppppppppssso..",
  "..opppppoppssso..",
  "..opppppoppssso..",
  "..oppppppppssso..",
  "..oppsppppsssso..",
  "..oppppppppssso..",
  "..opspppoppssso..",
  "..oppppooopssso..",
  "..oppspooopssso..",
  "..oppppooopssso..",
  "..oppppooopssso..",
  ".oppppppppppssso.",
  ".ooooooooooooooo.",
]

// The band ramp: [lit top line, second line, body, stripe, dark line, edge].
export const ORIGIN_LOOKS = [
  {
    key: "daily",
    title: "Daily capsule",
    emblemName: "sun",
    band: { top: "#fdf3d9", second: "#fae2a1", body: "#f4c542", stripe: "#e6b93e", dark: "#886e25", edge: "#6e591e" },
    emblem: SUN,
    palette: { o: "#06090d", w: "#ffffff", h: "#fff3c4", b: "#f4c542", l: "#8f5e0a" },
  },
  {
    key: "goal",
    title: "Goal reward",
    emblemName: "cup",
    band: { top: "#f7d9d8", second: "#eba19e", body: "#d6403a", stripe: "#c93c37", dark: "#772420", edge: "#601d1a" },
    emblem: CUP,
    palette: { o: "#06090d", w: "#fff0ec", h: "#ffb3a8", b: "#d6403a", l: "#7a1c1f" },
  },
  {
    key: "duel",
    title: "Duel capsule",
    emblemName: "crossed blades",
    band: { top: "#eaf3fb", second: "#c4dcf0", body: "#9ec3e6", stripe: "#92b8dd", dark: "#4a6580", edge: "#3b5167" },
    emblem: BLADES,
    palette: { o: "#06090d", h: "#e8f1f8", l: "#7d9bb8", g: "#f4c542", k: "#5a3d22", w: "#ffffff" },
  },
  {
    key: "pixel",
    title: "Pixel capsule",
    emblemName: "checker",
    band: { top: "#dcf4ee", second: "#8fdcc9", body: "#11a688", stripe: "#0f9a7f", dark: "#095b4b", edge: "#074a3c" },
    emblem: CHECKER,
    palette: { o: "#06090d", p: "#11a688", s: "#095b4b" },
  },
  {
    key: "war",
    title: "War capsule",
    emblemName: "tower",
    band: { top: "#e4daf5", second: "#b59ce6", body: "#7b4fd0", stripe: "#7048c2", dark: "#442b72", edge: "#35215a" },
    emblem: TOWER,
    palette: { o: "#06090d", p: "#7b4fd0", s: "#442b72" },
  },
  {
    key: "mission",
    title: "Mission capsule",
    band: { top: "#f1f9d6", second: "#d3e887", body: "#a4d007", stripe: "#99c206", dark: "#5c7a0c", edge: "#4a620a" },
  },
]

export const originBodyFile = ({ key }) => `canister-body-${key}.png`

export function drawEmblem(g, x0, y0, { emblem, palette }) {
  emblem.forEach((row, y) => [...row].forEach((cell, x) => {
    if (cell === ".") return
    g.fillStyle = palette[cell]
    g.fillRect(x0 + x, y0 + y, 1, 1)
  }))
}
