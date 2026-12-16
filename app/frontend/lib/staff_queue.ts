// After a name is kept or refused its row is gone: focus goes to the next row's first action, else to the panel's title.
export function focusAfterDecision(rows: HTMLElement[], decidedIndex: number, title: HTMLElement): HTMLElement {
  const next = rows[Math.min(Math.max(decidedIndex, 0), rows.length - 1)]
  return next?.querySelector<HTMLElement>("button, a[href]") ?? title
}

export function rowIndexOf(rows: HTMLElement[], origin: EventTarget | null): number {
  return rows.findIndex((row) => origin instanceof Node && row.contains(origin))
}
