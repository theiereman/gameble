module KeyLabelHelper
  # The words of a button that changes them: it keeps the width of the longest, and key_label.ts rolls to the next.
  def key_label(words, *others)
    tag.span(tag.span(words, class: "key-label__words", data: { room: [ words, *others ].max_by(&:length) }), class: "key-label")
  end
end
