// What each video of the tutorial shows: the part of the page it keeps and what happens in it.
import { sleep } from "./browser.mjs"

async function press(browser, selector) {
  const { x, y } = await browser.evaluate(`window.finger(document.querySelector(${JSON.stringify(selector)}))`)
  await browser.tap(x, y)
}

const scrollTo = (browser, selector, block) =>
  browser.evaluate(`document.querySelector(${JSON.stringify(selector)}).scrollIntoView({ block: "${block}" })`)

async function lay(browser, index, lane) {
  await press(browser, `[data-focus-key="hand:${index}"]`)
  await sleep(300)
  await press(browser, `.lanes-board__target[data-lane="${lane}"]`)
  await sleep(500)
}

async function layThree(browser) {
  for (const index of [0, 1, 2]) await lay(browser, index, index + 1)
}

async function reveal(browser) {
  await press(browser, "[data-duel-lanes-target=reveal]")
  await sleep(200)
  await browser.evaluate(`document.getElementById("tutorial-finger").remove()`)
  await browser.waitFor("#duel-board[data-staging]")
  await browser.waitFor("#duel-board:not([data-staging])")
}

// Rings one figure of the card at a time.
async function ring(browser, selector) {
  await browser.evaluate(`(() => {
    document.getElementById("tutorial-ring")?.remove()
    const box = document.querySelector(${JSON.stringify(`.deck-places__place:first-child ${selector}`)}).getBoundingClientRect()
    const ring = document.body.appendChild(document.createElement("div"))
    ring.id = "tutorial-ring"
    ring.style.cssText = "position:fixed;z-index:999;border:2px solid #ff4fd8;border-radius:2px;box-shadow:0 0 8px #000;pointer-events:none"
    Object.assign(ring.style, { left: box.left - 9 + "px", top: box.top - 4 + "px", width: box.width + 14 + "px", height: box.height + 4 + "px" })
    ring.animate([{ scale: 1.6, opacity: 0 }, { scale: 1, opacity: 1 }], 300)
  })()`)
}

// A short window: the board fits itself to it, and its cards stay large in the video.
const BOARD_HEIGHT = 700

export const scenes = [
  {
    name: "stats",
    ready: ".deck-places__place:first-child .card__cost",
    prepare: async (browser) => {
      // The neighbours' cost badges would stick into the frame.
      await browser.evaluate(`document.querySelectorAll(".deck-places__place:not(:first-child)")
        .forEach((place) => (place.style.visibility = "hidden"))`)
      await scrollTo(browser, ".deck-places__place:first-child", "center")
    },
    crop: [".deck-places__place:first-child .card"],
    margin: 14,
    posterAt: 0.3,
    play: async (browser) => {
      await sleep(600)
      for (const figure of [".card__duel-value--attack", ".card__duel-value--defence", ".card__cost"]) {
        await ring(browser, figure)
        await sleep(1700)
      }
    },
  },
  {
    // Filmed emptying a full deck and played backwards: the cards of a deck already hold their art.
    name: "deck",
    reversed: true,
    // Tall enough that the dock stays under the deck.
    height: 2400,
    ready: ".deck-places__place:first-child .card__cost",
    // The sheet above changes height with the deck, and the status line would read backwards.
    prepare: (browser) =>
      browser.evaluate(`document.querySelectorAll(".deck-editor__hero > :not(.deck-formation), .deck-formation__status")
        .forEach((element) => (element.style.display = "none"))`),
    crop: [".deck-formation__head", ".deck-formation__budget", ".deck-places__place:nth-child(-n + 12)"],
    posterAt: 0.99,
    play: async (browser) => {
      await sleep(1200)
      for (let left = 10; left > 0; left--) {
        await browser.evaluate(`(() => {
          [...document.querySelectorAll(".deck-place")].filter((place) => place.dataset.ref).at(-1).click()
          document.querySelector('[data-dock="place"] [data-action$="#remove"] button').click()
        })()`)
        await sleep(450)
      }
      await sleep(600)
    },
  },
  {
    name: "place",
    height: BOARD_HEIGHT,
    ready: ".lanes-player__hand .card__cost",
    crop: [".lanes-board__table", ".lanes-player"],
    margin: 4,
    posterAt: 0.99,
    play: async (browser) => {
      await sleep(400)
      await layThree(browser)
      await sleep(900)
    },
  },
  {
    name: "reveal",
    height: BOARD_HEIGHT,
    ready: ".lanes-player__hand .card__cost",
    prepare: layThree,
    crop: [".lanes-board__table", ".lanes-score", ".lanes-player__turn"],
    margin: 4,
    posterAt: 0.99,
    play: async (browser) => {
      await sleep(500)
      await reveal(browser)
      await sleep(1500)
    },
  },
  {
    name: "wear",
    height: BOARD_HEIGHT,
    ready: ".lanes-player__hand .card__cost",
    prepare: async (browser) => {
      await lay(browser, 0, 1)
      await lay(browser, 1, 2)
    },
    crop: ['.lanes-lane[data-lane="1"]', '.lanes-lane[data-lane="2"]'],
    margin: 4,
    posterAt: 0.99,
    play: async (browser) => {
      await sleep(300)
      await reveal(browser)
      await sleep(2000)
    },
  },
  {
    name: "win",
    ready: ".lanes-player__hand .card__cost",
    prepare: async (browser) => {
      await lay(browser, 3, 3)
      await press(browser, "[data-duel-lanes-target=reveal]")
      await browser.evaluate(`document.getElementById("tutorial-finger").remove()`)
      await browser.waitFor('#duel-board[data-result="shown"] .lanes-result__banner')
    },
    crop: [".lanes-result__banner"],
    posterAt: 0.99,
    play: () => sleep(5500),
  },
]
