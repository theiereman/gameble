export type Colours = Record<string, string>
export type Scheme = { ground: number; tint: number; accent: number; button: number }

export const THEME_KEYS: string[]
export const THEME_SCHEMES: Record<string, Scheme>
export function oklch(colour: string): { lightness: number; chroma: number; hue: number }
export function degreesApart(hue: number, other: number): number
export function themedTokens(tokens: Colours): string[]
export function tokenColours(tokensCss: string): Colours
export function themeColours(scheme: Scheme, tokens: Colours): Colours
export function contrastFailures(key: string, scheme: Scheme, tokens: Colours): string[]
export function menuThemesStylesheet(keys: string[], schemes: Record<string, Scheme>, tokensCss: string): string
