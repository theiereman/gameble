const channels = (colour) => [1, 3, 5].map((at) => parseInt(colour.slice(at, at + 2), 16) / 255)
const linear = (channel) => (channel <= 0.04045 ? channel / 12.92 : ((channel + 0.055) / 1.055) ** 2.4)
const encoded = (channel) => (channel <= 0.0031308 ? 12.92 * channel : 1.055 * channel ** (1 / 2.4) - 0.055)
const hexOf = (rgb) =>
  `#${rgb
    .map((channel) =>
      Math.round(channel * 255)
        .toString(16)
        .padStart(2, "0"),
    )
    .join("")}`

export function oklch(colour) {
  const [red, green, blue] = channels(colour).map(linear)
  const long = Math.cbrt(0.4122214708 * red + 0.5363325363 * green + 0.0514459929 * blue)
  const medium = Math.cbrt(0.2119034982 * red + 0.6806995451 * green + 0.1073969566 * blue)
  const short = Math.cbrt(0.0883024619 * red + 0.2817188376 * green + 0.6299787005 * blue)
  const a = 1.9779984951 * long - 2.428592205 * medium + 0.4505937099 * short
  const b = 0.0259040371 * long + 0.7827717662 * medium - 0.808675766 * short
  return {
    lightness: 0.2104542553 * long + 0.793617785 * medium - 0.0040720468 * short,
    chroma: Math.hypot(a, b),
    hue: ((Math.atan2(b, a) * 180) / Math.PI + 360) % 360,
  }
}

function linearRgb({ lightness, chroma, hue }) {
  const a = chroma * Math.cos((hue * Math.PI) / 180)
  const b = chroma * Math.sin((hue * Math.PI) / 180)
  const long = (lightness + 0.3963377774 * a + 0.2158037573 * b) ** 3
  const medium = (lightness - 0.1055613458 * a - 0.0638541728 * b) ** 3
  const short = (lightness - 0.0894841775 * a - 1.291485548 * b) ** 3
  return [
    4.0767416621 * long - 3.3077115913 * medium + 0.2309699292 * short,
    -1.2684380046 * long + 2.6097574011 * medium - 0.3413193965 * short,
    -0.0041960863 * long - 0.7034186147 * medium + 1.707614701 * short,
  ]
}

export const displayable = (colour) => linearRgb(colour).every((channel) => channel >= -0.0005 && channel <= 1.0005)

const CHROMA_NO_SCREEN_SHOWS = 0.5

function mostVividDisplayable(colour) {
  if (displayable(colour)) return colour

  let [displayed, tooVivid] = [0, colour.chroma]
  for (let halving = 0; halving < 20; halving++) {
    const chroma = (displayed + tooVivid) / 2
    if (displayable({ ...colour, chroma })) displayed = chroma
    else tooVivid = chroma
  }
  return { ...colour, chroma: displayed }
}

export const mostVividChroma = (colour) => mostVividDisplayable({ ...colour, chroma: CHROMA_NO_SCREEN_SHOWS }).chroma

export const hex = (colour) =>
  hexOf(linearRgb(mostVividDisplayable(colour)).map((channel) => encoded(Math.min(1, Math.max(0, channel)))))

function luminance(colour) {
  const [red, green, blue] = channels(colour).map(linear)
  return 0.2126 * red + 0.7152 * green + 0.0722 * blue
}

export function contrast(text, fill) {
  const [light, dark] = [luminance(text), luminance(fill)].sort((a, b) => b - a)
  return (light + 0.05) / (dark + 0.05)
}

export const degreesApart = (hue, other) => Math.abs(((hue - other + 540) % 360) - 180)
export const turned = (hue, degrees) => (hue + degrees + 360) % 360
