// The units a power summons in a season duel, 26 x 28, drawn like the avatars over a night scene in their family's tints.
// `half` is the left half of the unit, mirrored; `over` are the pieces laid on top, each at [x, y]; `shift` moves a unit
// whose face the card's ribbons would cover.
const W = 26
const H = 28

const SKIN = { P: "#f2c9a0", p: "#d09a70", m: "#a8624a", K: "#0b0f15" }
const UNITS = {
  recruit: {
    look: "a soldier under his helmet, his rifle at the shoulder",
    family: "fps",
    scene: "city",
    legend: {
      ...SKIN,
      G: "#7c9a55",
      g: "#536b3a",
      l: "#a3c276",
      S: "#39492a",
      R: "#e05a4e",
      r: "#a83a35",
      V: "#64804a",
      v: "#435733",
      T: "#b9965e",
      t: "#8a6c40",
      X: "#8f98a0",
      x: "#4d5866",
      Y: "#2b333d",
    },
    half: [
      "",
      "",
      "",
      ".........gGGG",
      ".......gGGGGG",
      "......gGGllGG",
      ".....gGGllGGG",
      ".....gGGlGGGG",
      "....gGGGGGGGG",
      "....gGGGGGGGG",
      "....SSSSSSSSS",
      "...SSSSSSSSSS",
      ".....pPPPPPPP",
      ".....pPPKKPPP",
      ".....pPPKKPPP",
      ".....pPPPPPPp",
      ".....pPPPPPPP",
      "......pPPPPmm",
      ".......pPPPPP",
      "......RRRRRRR",
      "......rRRRRRR",
      "...gVVVrrrrrr",
      "..gVVVVvVVVVV",
      ".gVVVVVvTTTVV",
      ".gVVVVVvTtTVV",
      "gVVVgVVvTTTVV",
      "gVVVgVVvVVVVV",
      "gVVVgVVvTTTVV",
    ],
    over: [
      [
        15,
        17,
        [
          ".........X",
          "........XX",
          ".......XX.",
          "......XX..",
          "....YXX...",
          "...YYX....",
          "..YYYY....",
          ".YYxPP....",
          "YYYxPp....",
          "YY.Y......",
          "Y..Y......",
        ],
      ],
    ],
  },
  titan: {
    look: "a war robot and its single lit eye",
    family: "fps",
    scene: "city",
    legend: {
      O: "#f08a3c",
      o: "#a8541c",
      G: "#8d9668",
      g: "#5f6845",
      l: "#b5bd8c",
      S: "#39422f",
      K: "#0b0f15",
      Y: "#ffd34d",
      W: "#fff6d0",
      D: "#232a22",
      X: "#8f98a0",
      R: "#ff5a5a",
    },
    half: [
      "",
      "",
      "",
      "",
      ".......gGGGGG",
      "......gGGllll",
      "......gGGGGGG",
      "......gGKKKKK",
      "......gGKKKKK",
      "......gGKKKKK",
      "......gGGGGGG",
      ".......gSSSSS",
      ".........SSSS",
      ".ggggg...SSSS",
      "gGGGGGgGGGGGG",
      "gGllGGgGlllll",
      "gGOOGGgGGGGGG",
      "gGOoGGgGOOGGG",
      "gGOOGGgGOoGDD",
      "gGGGGGgGOOGGG",
      "ggggggg.GGGDD",
      ".SSSS.gGGGGGG",
      ".SDDS.gGGGGDD",
      ".SSSS.ggGGGGG",
      "gGGGGg.gggggg",
      "gGllGg..SSSSS",
      "gGGGGg.gGGGGG",
      "ggGGgg.gGGllG",
    ],
    over: [
      [12, 7, ["YYYY", "YWWY", "YYYY"]],
      [18, 0, ["R", "X", "X", "X"]],
    ],
  },
  companion: {
    look: "a ranger in a green hood, sword in hand",
    family: "rpg",
    scene: "forest",
    legend: {
      ...SKIN,
      G: "#3fcf8e",
      g: "#1f7d57",
      d: "#124a36",
      l: "#8ff0c2",
      H: "#d4622a",
      h: "#9c4019",
      B: "#8a5a33",
      b: "#5e3b20",
      Y: "#ffd34d",
      X: "#dfe6ec",
      x: "#8f98a0",
    },
    half: [
      "",
      "",
      "..........GGG",
      "........GGGGl",
      ".......GGGGll",
      "......GGGGGGG",
      ".....GGGGgggg",
      ".....GGGgHHHH",
      "....GGGgHHHHH",
      "....GGGgHHhHH",
      "....GGgdHPPPH",
      "....GGgdPPPPP",
      "....GGgdPKKPP",
      "....GGgdPKKPP",
      "....GGgdPPPPp",
      "....GGggPPPPP",
      ".....GGgdPPmm",
      ".....GGGgdPPP",
      "....gGGGGgggg",
      "...gGGGGGGBBY",
      "..gGGGGGGGGBB",
      ".gGGlGGGGGGGg",
      ".gGlGGGGGGGGg",
      "gGGGGGGGGGGGg",
      "gGGGGgGGGGGGg",
      "gGGGGgGGGGGGg",
      "gGGGGgGGlGGGg",
      "gGGGgGGGlGGGg",
    ],
    over: [
      [
        21,
        8,
        [
          "..X..",
          "..X..",
          "..Xx.",
          "..Xx.",
          "..Xx.",
          "..Xx.",
          "..Xx.",
          "..Xx.",
          "..Xx.",
          "..Xx.",
          "YYYYY",
          "..B..",
          ".PPP.",
          ".Ppp.",
          "..Y..",
        ],
      ],
    ],
  },
  "ashen-spirit": {
    look: "a hooded skull with ember eyes and a burning blade",
    family: "rpg",
    scene: "eclipse",
    legend: {
      A: "#8d8794",
      a: "#5f5a68",
      d: "#3a3742",
      l: "#bdb6c4",
      K: "#0b0f15",
      F: "#ff9a3c",
      f: "#d9541e",
      Y: "#ffe07a",
      C: "#c9c2b4",
      c: "#8e8778",
    },
    half: [
      "",
      "",
      "..........AAA",
      "........AAAAl",
      ".......AAAAAA",
      "......AAAAAAa",
      ".....AAAAaaaa",
      ".....AAAaKKKK",
      "....AAAaKKKCC",
      "....AAAaKKCCC",
      "....AAaKKCCCC",
      "....AAaKKCCCC",
      "....AAaKKCFFC",
      "....AAaKKCYFC",
      "....AAaKKCCCC",
      "....AAaKKcCCK",
      ".....AAaKKCCC",
      ".....AAaKKcKc",
      "....aAAAaKKcC",
      "...aAAAAAaaaa",
      ".llAAAAfAAAAd",
      "lllAAAffAAAAd",
      "aaAAAAFfAAAAd",
      ".aAAAAAAAfAAd",
      "aAAAdAAAffAAd",
      "aAAdAAAAFfAAd",
      "aAAdAAAAAAAAd",
      "aAfdAAfAAAAAd",
    ],
    over: [
      [
        20,
        3,
        [
          "...FF.",
          "..FYF.",
          "..fFF.",
          "..FFf.",
          "..FYF.",
          "..fFF.",
          "..FYF.",
          "..FFf.",
          "..fYF.",
          "..FFF.",
          "..fFf.",
          "..FYF.",
          "..fFF.",
          "ccccccc",
          "...c..",
          "..CCC.",
          "..CcC.",
          "...c..",
        ],
      ],
    ],
  },
  regiment: {
    look: "three helmets behind their shields, under a banner",
    family: "strategy",
    scene: "banner",
    legend: {
      X: "#c3cdd6",
      x: "#7f8b97",
      k: "#4d5866",
      K: "#0b0f15",
      T: "#4fd1c5",
      t: "#25877f",
      d: "#14504c",
      Y: "#ffd34d",
      y: "#b6983b",
      B: "#8a5a33",
      W: "#eafffc",
    },
    half: [
      "",
      "",
      "",
      "..W..........",
      "..X..........",
      ".XXX........T",
      ".xXx.......TT",
      "..B........TT",
      "..B........TT",
      "..BT......XTT",
      "..BT.....XXTT",
      "..BXX...XXXTT",
      ".XBTXX.XXXXXX",
      "xXXTXXxXXXXXX",
      "xXXTXXxXXKKKK",
      "xKKKKXxXXKKKX",
      "xXXKXXxXXXXKK",
      "xXXKXXxxXXXKK",
      ".xXKXx.xXXXKK",
      "..xxx.xxxXXXX",
      "TTTTt..YYYYYY",
      "WTTTTtYYTTTWW",
      "TWTTTtYTTTTTW",
      "TTWTTtYWTTTTT",
      "YYTWTtYWWTTYY",
      "YYTTTtYWTTTYY",
      "TTWTTtYTTTTTW",
      "TWTTTtYYTTTWW",
    ],
    over: [],
  },
  ant: {
    look: "an ant seen from the front",
    family: "survival",
    scene: "grass",
    shift: 2,
    legend: { A: "#d9653a", a: "#9c3d20", l: "#f29a6b", d: "#5f2213", K: "#0b0f15", W: "#ffffff" },
    half: [
      "",
      "...dd........",
      "..dddd.......",
      "..dd.d.......",
      ".....dd......",
      "......dd.....",
      ".......dd....",
      "........dAAAA",
      "......AAAAAAl",
      ".....AAAAAAll",
      "....AAAAAAAll",
      "....AKKKAAAAA",
      "...AAKWKKAAAA",
      "...AAKKKKAAAA",
      "...AAKKKKAAAA",
      "...aAAKKAAAAA",
      "....aAAAAAAAA",
      "....aaAAAAAAA",
      ".....daaAAAAA",
      "....ddd.aaaaa",
      "....dd...dKKK",
      ".....ddd..aaa",
      "..dd...dAAAAA",
      ".dd.ddaAAAAll",
      "dd....aAAAAAA",
      "d..ddd.aaAAAA",
      "..dd....aAAll",
      ".dd.....aAAAA",
    ],
    over: [],
  },
  zombie: {
    look: "a zombie raising a hand over the graves",
    family: "survival",
    scene: "graves",
    shift: 2,
    legend: {
      Z: "#8fc46a",
      z: "#5b8a45",
      d: "#35592d",
      K: "#0b0f15",
      Y: "#ffe86b",
      H: "#3a2c23",
      h: "#57443a",
      R: "#c0392f",
      W: "#f1ead6",
      B: "#5a7fa8",
      b: "#3b5877",
      V: "#c9bfa6",
      v: "#8f8670",
    },
    half: [
      "",
      "",
      "",
      "........HHHHH",
      "......HHHHHhH",
      ".....HHHHHhHH",
      ".....HHHHHHHH",
      ".....zHHZHHZH",
      ".....zZZZZZZZ",
      ".....zZKKKZZZ",
      "....zzKKKKKZZ",
      "....zzKKYYKZZ",
      "....zzKKYYKZz",
      ".....zZKKKZZz",
      ".....zZZZZZZK",
      ".....zzZZZZZZ",
      "......zKKKKKK",
      "......zKWKWKW",
      "......zzKKKKK",
      ".......zzZZZZ",
      ".......VVzzzz",
      "....BBVVVVVVV",
      "...bBBBBBBBBB",
      "..zzVVVVVVVVV",
      ".zZZVvVVVVVVV",
      ".zZzbBBBBBBBB",
      ".zZzbBBBBBBBB",
      ".zZzvVVVVVVVV",
    ],
    over: [
      [0, 12, ["Z.Z.", "ZZZZ", "zZZZ", ".ZZz", ".zZ.", ".zZ.", ".zZZ", "..zZ", "..zZ", "...z"]],
      [8, 8, ["R", "RR", ".R"]],
      [14, 22, ["RR..", ".RRR", "..R."]],
      [22, 22, ["....", "Zzz.", "ZZZz", "zZz."]],
    ],
  },
  duplicant: {
    look: "a wide-eyed miner with his lamp and his pickaxe",
    family: "management",
    scene: "cave",
    shift: 2,
    legend: {
      ...SKIN,
      H: "#ff8a3c",
      h: "#c9551a",
      W: "#ffffff",
      Y: "#ffd34d",
      y: "#b6983b",
      L: "#fffbe0",
      C: "#f0ead8",
      c: "#b8b09a",
      B: "#4f86b8",
      b: "#335c82",
      R: "#f0a08a",
      X: "#c3cdd6",
      x: "#7f8b97",
      T: "#8a5a33",
    },
    half: [
      "....h........",
      "....Hh..h....",
      "....HHh.HH..H",
      "...hHHHHHHHHH",
      "..hhHHHHHHHHH",
      "...hHHHHHHHHH",
      "...yYYYYYYYLL",
      "...yYYYYYYLLL",
      "..pPPPPPPPPPP",
      "..pPPWWWWPPPP",
      ".pPPWWWWWWPPP",
      "ppPPWWWKKWPPP",
      "ppPPWWWKKWPPP",
      "ppPPPWWWWPPPp",
      ".pPRRPPPPPPPP",
      "..pRRPPPPPPPP",
      "..pPPPPmPPPPP",
      "...pPPPPmmmmm",
      "....pPPPPPPPP",
      "......ppppppp",
      "........pPPPP",
      ".....cCCCCCCC",
      "....cCCCBCCCC",
      "...cCCCCBCCCC",
      "...cCcCCBBBBB",
      "...cCcCBBYBBB",
      "...cCcCBBBBBB",
      "...pPcCBBbBBB",
    ],
    over: [
      [
        17,
        15,
        [
          "..XXX..",
          ".XXTXX.",
          "XxKTKxX",
          "x..T..x",
          "...T...",
          "..PPP..",
          "..PPp..",
          "..CT...",
          ".CCT...",
          "CCcT...",
          "Cc.T...",
          "...T...",
        ],
      ],
    ],
  },
  mugman: {
    look: "a mug-headed fellow with a striped straw",
    family: "arcade",
    scene: "rays",
    shift: 2,
    legend: {
      B: "#4f9be0",
      b: "#2c639c",
      l: "#a3d2ff",
      W: "#ffffff",
      w: "#c9d6e2",
      K: "#0b0f15",
      R: "#e05a4e",
      r: "#a83a35",
      P: "#ff9fbf",
      Y: "#ffd34d",
      y: "#c79a24",
      M: "#f4f7fa",
    },
    half: [
      "",
      "",
      "",
      "",
      "....wWWWWWWWW",
      "....wKKKKKKKK",
      "....bBBBBBBBB",
      "....bBlBBBBBB",
      "....bBlBWWWBB",
      "....bBBWWWWWB",
      "....bBBWWWKWB",
      "....bBBWWKKWB",
      "....bBBWWKKWB",
      "....bBBBWWWBB",
      "....bBPPBBBRR",
      ".....bPPBKBBR",
      ".....bBBBBKKK",
      "......bBBBBBB",
      ".......bbbbbb",
      "...........KK",
      ".....rRRRRRRR",
      "....rRRRRRWRR",
      "...KKrRRRRRRR",
      "..KK.rRRRRRRR",
      ".KK..rRRRRRRR",
      "MMM..rYYYYYYY",
      "MMMM.yYWYYYYY",
      "MMM..yYYYYYYY",
    ],
    over: [
      [15, 0, ["..WR", ".WR.", ".RW.", ".WR."]],
      [0, 7, ["..bb", ".bbb", "bb..", "bb..", "bb..", "bb..", ".bbb", "..bb"]],
    ],
  },
}

// Night, dark, mid and light of a family's scene.
const TONES = {
  fps: ["#1a1420", "#2c1a22", "#4a2622", "#7a3a2a"],
  rpg: ["#15191f", "#262419", "#453b1d", "#7d6a2c"],
  strategy: ["#0e1a22", "#122b33", "#1a464a", "#2a716c"],
  survival: ["#10191a", "#18281f", "#2a4429", "#4b6f3c"],
  management: ["#181619", "#2a211d", "#463324", "#6f5036"],
  arcade: ["#1c1226", "#35183f", "#5a2459", "#8c3580"],
}
const SCENES = {
  city: (p, [n, d, m, l]) => {
    sky(p, n, n, d)
    disc(p, 12.5, 12, 11.5, d)
    disc(p, 12.5, 12, 9.5, m)
    for (const [x, top, w] of [
      [0, 15, 3],
      [3, 12, 3],
      [6, 17, 3],
      [17, 16, 3],
      [20, 13, 3],
      [23, 17, 3],
    ]) {
      box(p, x, top, w, H - top, n)
      p(x + 1, top + 2, l)
      p(x + 1, top + 5, m)
    }
  },
  forest: (p, [n, d, m, l]) => {
    sky(p, n, n, d)
    disc(p, 12.5, 11, 11, d)
    disc(p, 12.5, 11, 9.5, m)
    for (const [x, w] of [
      [1, 2],
      [5, 1],
      [19, 1],
      [23, 2],
    ])
      box(p, x, 0, w, H, n)
    for (let x = 0; x < W; x++) for (let y = 0; y < 2 + ((x * 7) % 3); y++) p(x, y, d)
  },
  eclipse: (p, [n, d, m, l]) => {
    sky(p, n, n, d)
    disc(p, 12.5, 10, 11.5, l)
    disc(p, 12.5, 10, 10.5, n)
    box(p, 0, 23, W, 5, d)
  },
  banner: (p, [n, d, m, l]) => {
    sky(p, n, d, m)
    box(p, 8, 1, 10, 8, l)
    box(p, 9, 2, 8, 6, m)
    box(p, 12, 3, 2, 4, "#ffd34d")
    box(p, 11, 4, 4, 2, "#ffd34d")
  },
  grass: (p, [n, d, m, l]) => {
    sky(p, n, n, d)
    disc(p, 12.5, 12, 12, d)
    for (let x = 0; x < W; x++) {
      const top = 19 - ((x * 5) % 7)
      box(p, x, top, 1, H - top, x % 3 ? m : l)
    }
    box(p, 0, 23, W, 5, d)
  },
  graves: (p, [n, d, m, l]) => {
    sky(p, n, n, d)
    disc(p, 12.5, 10, 11, d)
    disc(p, 12.5, 10, 9.5, m)
    for (const [x, top] of [
      [0, 17],
      [20, 16],
    ]) {
      box(p, x + 1, top - 1, 4, 1, m)
      box(p, x, top, 6, 11, m)
      box(p, x + 2, top + 2, 2, 1, d)
    }
    box(p, 0, 25, W, 3, d)
  },
  cave: (p, [n, d, m, l]) => {
    sky(p, d, d, d)
    for (let x = 0; x < W; x++) {
      box(p, x, 0, 1, 2 + ((x * 11) % 4), n)
      box(p, x, 24 - ((x * 7) % 4), 1, 8, n)
    }
    for (const [x, y] of [
      [23, 7],
      [22, 3],
      [24, 21],
      [0, 20],
    ]) {
      p(x, y, "#66c0f4")
      p(x, y + 1, "#2a6f9a")
      p(x + 1, y + 1, "#66c0f4")
    }
    for (let y = 3; y < 22; y++) {
      p(1, y, m)
      p(4, y, m)
      if (y % 3 === 0) box(p, 1, y, 4, 1, m)
    }
  },
  rays: (p, [n, d, m]) => {
    for (let y = 0; y < H; y++)
      for (let x = 0; x < W; x++) {
        const a = Math.atan2(y - 15, x - 12.5)
        p(x, y, Math.floor(((a + Math.PI) / Math.PI) * 8) % 2 ? d : m)
      }
    for (const [x, y] of [
      [1, 3],
      [23, 4],
      [24, 17],
    ])
      p(x, y, "#ffffff")
  },
}
function box(p, x, y, w, h, c) {
  for (let j = y; j < y + h; j++) for (let i = x; i < x + w; i++) p(i, j, c)
}
function disc(p, cx, cy, r, c) {
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) if ((x - cx) ** 2 + (y - cy) ** 2 <= r * r) p(x, y, c)
}
function sky(p, a, b, c) {
  for (let y = 0; y < H; y++)
    for (let x = 0; x < W; x++) {
      const t = y / H
      p(x, y, t < 0.36 ? a : t < 0.4 ? ((x + y) % 2 ? a : b) : t < 0.66 ? b : t < 0.7 ? ((x + y) % 2 ? b : c) : c)
    }
  for (const [x, y] of [
    [2, 2],
    [9, 4],
    [15, 1],
    [24, 3],
    [12, 7],
  ])
    p(x, y, "#8fa3b8")
}
function paint({ family, scene, shift = 0, legend, half, over = [] }) {
  const px = Array.from({ length: H }, () => Array(W).fill(null))
  const p = (x, y, c) => {
    if (x >= 0 && x < W && y >= 0 && y < H) px[y][x] = c
  }
  const lay = (x0, y0, rows, mirror) =>
    rows.forEach((row, y) =>
      [...row].forEach((k, x) => {
        if (k === ".") return
        if (!legend[k]) throw new Error(`no colour ${k}`)
        p(x0 + x + shift, y0 + y, legend[k])
        if (mirror) p(W - 1 - x + shift, y0 + y, legend[k])
      }),
    )
  SCENES[scene](p, TONES[family])
  lay(0, 0, half, true)
  over.forEach(([x, y, rows]) => lay(x, y, rows))
  return px
}

// The exporter's own form: a character per colour.
function gridOf(pixels) {
  const legend = {}
  const known = new Map()
  const grid = pixels.map((row) =>
    row
      .map((colour) => {
        if (!known.has(colour)) {
          known.set(colour, String.fromCharCode(0x100 + known.size))
          legend[known.get(colour)] = colour
        }
        return known.get(colour)
      })
      .join(""),
  )
  return { legend, grid }
}

export const DUEL_TOKENS = Object.fromEntries(
  Object.entries(UNITS).map(([name, unit]) => [`duel-token-${name}`, { look: unit.look, ...gridOf(paint(unit)) }]),
)
