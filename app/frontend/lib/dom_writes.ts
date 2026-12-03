export function writeText(element: Element | null, text: string): void {
  if (element && element.textContent !== text) element.textContent = text
}

export function writeData(element: HTMLElement, name: string, value: string | null): void {
  if (value === null) {
    if (name in element.dataset) delete element.dataset[name]
  } else if (element.dataset[name] !== value) element.dataset[name] = value
}

export function writeFlag(element: Element, name: string, on: boolean): void {
  if (on) writeAttribute(element, name, "true")
  else if (element.hasAttribute(name)) element.removeAttribute(name)
}

export function writeAttribute(element: Element, name: string, value: string): void {
  if (element.getAttribute(name) !== value) element.setAttribute(name, value)
}

export function writeHidden(element: HTMLElement | null, hidden: boolean): void {
  if (element && element.hidden !== hidden) element.hidden = hidden
}

export function writeDisabled(element: HTMLButtonElement | HTMLInputElement | null, disabled: boolean): void {
  if (element && element.disabled !== disabled) element.disabled = disabled
}

export function writeChecked(input: HTMLInputElement, checked: boolean): void {
  if (input.checked !== checked) input.checked = checked
}

export function writeValue(input: HTMLInputElement, value: string): void {
  if (input.value !== value) input.value = value
}

// A button kept focusable while it can do nothing: aria-disabled, with the label that names what it would act on.
export function writeWrappedButton(wrapper: HTMLElement, disabled: boolean, label: string): void {
  const button = wrapper.querySelector("button")
  if (!button) return
  writeFlag(button, "aria-disabled", disabled)
  writeAttribute(button, "aria-label", label)
}
