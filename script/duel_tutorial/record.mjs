// Records each scene of the duel tutorial in each locale. Run through script/duel_tutorial/record.
import { execFileSync } from "node:child_process"
import { mkdirSync, mkdtempSync, rmSync, statSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { launch, sleep } from "./browser.mjs"
import { scenes } from "./scenes.mjs"

const OUTPUT = "app/frontend/images/tutorial"
const LOCALES = ["en", "fr"]
const VIDEO_WIDTH = 640
const FRAME_RATE = 15

const wanted = process.argv.slice(2)
const browser = await launch({ width: 390, height: 844, scale: 2 })

// A fingertip drawn over the page, since a recording has no pointer of its own.
const FINGER = `
  window.finger = async (element) => {
    let dot = document.getElementById("tutorial-finger")
    if (!dot) {
      dot = document.body.appendChild(document.createElement("div"))
      dot.id = "tutorial-finger"
      dot.setAttribute("popover", "manual")
      dot.style.cssText = "position:fixed;inset:auto;margin:0;padding:0;left:195px;top:844px;width:30px;height:30px;border-radius:50%;background:rgb(255 255 255 / 45%);border:2px solid #fff;box-shadow:0 0 12px #000;pointer-events:none;transition:left .5s,top .5s,scale .15s"
      dot.showPopover()
      dot.getBoundingClientRect()
    }
    const box = element.getBoundingClientRect()
    dot.style.left = box.left + box.width / 2 - 15 + "px"
    dot.style.top = box.top + box.height / 2 - 15 + "px"
    await new Promise((done) => setTimeout(done, 600))
    dot.style.scale = "0.7"
    await new Promise((done) => setTimeout(done, 160))
    dot.style.scale = "1"
    const centre = element.getBoundingClientRect()
    return { x: centre.left + centre.width / 2, y: centre.top + centre.height / 2 }
  }
`

function seed(scene) {
  const output = execFileSync("bin/rails", ["runner", "script/duel_tutorial/seed.rb", scene], { encoding: "utf8" })
  return JSON.parse(output.trim().split("\n").at(-1))
}

// The rectangle around every element the selectors match, in page pixels.
function frameOf(selectors, margin) {
  return browser.evaluate(`(() => {
    const boxes = ${JSON.stringify(selectors)}.flatMap((selector) => [...document.querySelectorAll(selector)])
      .map((element) => element.getBoundingClientRect()).filter((box) => box.width && box.height)
    const left = Math.max(0, Math.min(...boxes.map((box) => box.left)) - ${margin})
    const top = Math.max(0, Math.min(...boxes.map((box) => box.top)) + scrollY - ${margin})
    const right = Math.min(innerWidth, Math.max(...boxes.map((box) => box.right)) + ${margin})
    const bottom = Math.max(...boxes.map((box) => box.bottom)) + scrollY + ${margin}
    return { x: left, y: top, width: right - left, height: bottom - top }
  })()`)
}

async function film(clip, { play, reversed }, directory) {
  const frames = []
  let playing = true
  const scale = VIDEO_WIDTH / (clip.width * 2)
  const capture = async () => {
    while (playing) {
      const at = performance.now()
      const { data } = await browser.page("Page.captureScreenshot", {
        format: "jpeg",
        quality: 92,
        clip: { ...clip, scale },
        // The emptied deck scrolls the page, which must not take the frame with it. Only there: capturing beyond the
        // viewport resizes it for the length of the shot, and a tap sent meanwhile lands elsewhere.
        captureBeyondViewport: !!reversed,
      })
      const file = join(directory, `${String(frames.length).padStart(4, "0")}.jpg`)
      writeFileSync(file, Buffer.from(data, "base64"))
      frames.push({ file, at })
    }
  }
  const capturing = capture()
  await play(browser)
  playing = false
  await capturing
  return frames
}

// The same frames from the last to the first, each shown as long as it was.
function backwards(frames) {
  const end = frames.at(-1).at
  return frames.map(({ file }, index) => ({ file, at: end - (frames[index + 1]?.at ?? end) })).reverse()
}

function encode(frames, name, posterAt) {
  const list = join(tmpdir(), `${name}.txt`)
  const lines = frames.flatMap(({ file, at }, index) => {
    const next = frames[index + 1]?.at ?? at + 1000 / FRAME_RATE
    return [`file '${file}'`, `duration ${((next - at) / 1000).toFixed(4)}`]
  })
  writeFileSync(list, [...lines, `file '${frames.at(-1).file}'`].join("\n"))
  const video = join(OUTPUT, `${name}.mp4`)
  const poster = join(OUTPUT, `${name}.jpg`)
  const run = (...args) => execFileSync("ffmpeg", ["-y", "-loglevel", "error", ...args])
  run(
    ...["-f", "concat", "-safe", "0", "-i", list, "-an", "-vf", `fps=${FRAME_RATE},scale=${VIDEO_WIDTH}:-2`],
    ...["-c:v", "libx264", "-preset", "veryslow", "-crf", "28", "-pix_fmt", "yuv420p", "-movflags", "+faststart", video],
  )
  const seconds = (frames.at(-1).at - frames[0].at) / 1000
  run("-ss", (seconds * posterAt).toFixed(2), "-i", video, "-frames:v", "1", "-q:v", "5", poster)
  rmSync(list)
  console.log(`${video}: ${seconds.toFixed(1)} s, ${Math.round(statSync(video).size / 1024)} KB`)
}

mkdirSync(OUTPUT, { recursive: true })
try {
  for (const scene of scenes.filter(({ name }) => !wanted.length || wanted.includes(name))) {
    for (const locale of LOCALES) {
      const { path } = seed(scene.name)
      const url = `${process.env.BASE_URL}/dev/sign-in?as=0&to=/${locale}${path}`
      await browser.resize(scene.height)
      await browser.page("Page.navigate", { url })
      await browser.waitFor(scene.ready)
      await sleep(3500)
      await browser.evaluate(`document.querySelectorAll("dialog[open]").forEach((dialog) => dialog.remove())`)
      await browser.evaluate(FINGER)
      if (scene.prepare) await scene.prepare(browser)
      const clip = scene.clip ?? (await frameOf(scene.crop, scene.margin ?? 8))
      const directory = mkdtempSync(join(tmpdir(), "duel-tutorial-frames-"))
      const frames = await film(clip, scene, directory)
      encode(scene.reversed ? backwards(frames) : frames, `${scene.name}-${locale}`, scene.posterAt)
      rmSync(directory, { recursive: true })
    }
  }
} finally {
  await browser.close()
}
