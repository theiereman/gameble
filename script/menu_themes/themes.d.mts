export type ThemeBack = { key: string; primary: string; secondary: string }
export type Colours = Record<string, string>

export const THEME_BACKS: ThemeBack[]
export function oklch(colour: string): { lightness: number; chroma: number; hue: number }
export function degreesApart(hue: number, other: number): number
export type Hues = { accent: number; button: number }
export function themeHues(backs: ThemeBack[], tokens: Colours): Record<string, Hues>
export function themedTokens(tokens: Colours): string[]
export function tokenColours(tokensCss: string): Colours
export function themeColours(hues: Hues, tokens: Colours): Colours
export function contrastFailures(key: string, hues: Hues, tokens: Colours): string[]
export function menuThemesStylesheet(backs: ThemeBack[], tokensCss: string): string
