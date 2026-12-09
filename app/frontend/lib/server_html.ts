export function serverTemplate(html: string, doc: Document = document): HTMLTemplateElement {
  const template = doc.createElement("template")
  template.innerHTML = html
  return template
}

export const templateMarkup = (template: HTMLTemplateElement): string =>
  Array.from(template.content.children)
    .map((element) => element.outerHTML)
    .join("")
