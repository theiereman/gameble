module CrestEditorHelper
  CREST_NAME_GROUPS = { shape: "shapes", pattern: "patterns", color_1: "palette", color_2: "palette", icon: "icons", icon_color: "palette" }.freeze
  CREST_ICON_VIEW_BOX = "8 10 16 16".freeze

  def crest_choice_name(field, key) = t("squads.crest.#{CREST_NAME_GROUPS.fetch(field)}.#{key}")

  def crest_choice_names = Game::Squads::CrestPieces::CHOICES.to_h { |field, keys| [ field, keys.index_with { crest_choice_name(field, it) } ] }

  def crest_preview_label(choice)
    names = Game::Squads::CrestPieces::CHOICES.keys.to_h { [ it, crest_choice_name(it, choice.public_send(it)).downcase ] }
    t("squads.crest.preview_label", **names)
  end

  def crest_preview_layers
    { shape: crest_layer_data("layer swatch", layer: "shape", field: "color_1"), pattern: crest_layer_data("layer swatch", layer: "pattern", field: "color_2"),
      icon: crest_layer_data("layer swatch", layer: "icon", field: "icon_color") }
  end

  def crest_layer_data(targets, **data) = { crest_editor_target: targets, **data }

  def crest_layer(file, swatch, data: nil) = tag.g(CrestComponent.piece(file), class: "crest-swatch--#{swatch}", data:)

  def crest_drawing(*layers, icon: false)
    tag.svg(safe_join(layers), class: class_names("crest-editor__drawing", "crest-editor__drawing--icon": icon), viewBox: icon ? CREST_ICON_VIEW_BOX : CrestComponent::VIEW_BOX,
      aria: { hidden: true }, focusable: false)
  end

  def crest_templates
    shapes, patterns, icons = Game::Squads::CrestPieces::CHOICES.values_at(:shape, :pattern, :icon)
    pieces = shapes.map { [ "shape", it, CrestComponent.shape_file(it) ] } +
      shapes.product(patterns).map { |shape, pattern| [ "pattern", "#{shape}-#{pattern}", CrestComponent.pattern_file(shape, pattern) ] } +
      icons.map { [ "icon", it, CrestComponent.icon_file(it) ] }
    safe_join(pieces.map { |layer, key, file| tag.template(file && ShellHelper.pixel_source(file).html_safe, data: { crest_editor_target: "template", layer:, key: }) })
  end
end
