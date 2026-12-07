export type ThemeBack = { key: string; primary: string; secondary: string }
export type Colours = Record<string, string>

export const THEME_BACKS: ThemeBack[]
export function oklch(colour: string): { lightness: number; chroma: number; hue: number }
export function degreesApart(hue: number, other: number): number
export function themeHues(back: ThemeBack, tokens: Colours): { accent: number; button: number }
export function tokenColours(tokensCss: string): Colours
export function themeColours(back: ThemeBack, tokens: Colours): Colours
export function contrastFailures(back: ThemeBack, tokens: Colours): string[]
export function menuThemesStylesheet(backs: ThemeBack[], tokensCss: string): string
