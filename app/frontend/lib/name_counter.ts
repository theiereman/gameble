export function counterText(length: number, max: number): string {
  return `${length} / ${max}`
}

export function isOver(length: number, max: number): boolean {
  return length > max
}
