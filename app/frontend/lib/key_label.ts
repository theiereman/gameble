export function writeKeyLabel(button: Element | null, text: string): void {
  const words = button?.querySelector<HTMLElement>(".key-label__words")
  if (words && words.textContent !== text) words.textContent = text
}
