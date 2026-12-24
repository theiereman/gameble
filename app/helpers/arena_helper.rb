module ArenaHelper
  ART_SIZE = { hand: [ 44, 40 ], slot: [ 44, 40 ], deck: [ 40, 36 ] }.freeze
  SHARDS = 12

  LOCK_PATH = '<rect x="5" y="11" width="14" height="10"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/>'

  ARROW_PATHS = { up_right: "M7 17 17 7M9 7h8v8", up_left: "M17 17 7 7M15 7H7v8", down_right: "M7 7l10 10M17 9v8H9", down_left: "M17 7 7 17M7 9v8h8" }.freeze

  def arena_family_icon(family) = image_tag(vite_asset_path("images/pixel/family-#{family}.svg"), alt: "", class: "arena-icon arena-icon--family")

  def arena_lock_icon = arena_svg(LOCK_PATH, class: "arena-icon arena-icon--lock")

  def arena_edge_arrow(side, edge)
    vertical = side == :mine ? "up" : "down"
    horizontal = edge == :left ? "right" : "left"
    arena_svg(%(<path d="#{ARROW_PATHS.fetch(:"#{vertical}_#{horizontal}")}"/>), class: "arena-slot__arrow arena-slot__arrow--#{edge}")
  end

  def native_arena? = hotwire_native_app? && app_bridge_components.include?("arena")

  def arena_card_title(face) = face.token ? t("duels.arena.tokens.#{face.token}") : face.title

  def arena_title_fit(title)
    longest = title.split.map(&:length).max.to_i
    if longest >= 11 then "arena-card__name--longer"
    elsif longest >= 9 then "arena-card__name--long"
    end
  end

  def arena_family_name(family) = t("duels.arena.families.#{family}.name")

  def arena_power_text(face)
    return t("duels.arena.powers.#{face.power}.text") if face.power
    return t("duels.arena.link.text", family: arena_family_name(face.family)) if face.rarity == :rare
    return t("duels.arena.tokens.summoned") if face.token

    nil
  end

  def arena_power_name(face)
    return t("duels.arena.powers.#{face.power}.name") if face.power

    t("duels.arena.link.name") if face.rarity == :rare
  end

  def arena_art(face, size)
    width, height = ART_SIZE.fetch(size)
    cover = arena_cover(face)
    return tag.span(arena_family_icon(face.family), class: "arena-card__art arena-card__art--icon") if cover.blank?

    tag.span(class: "arena-card__art", data: { controller: "card-art", card_art_url_value: cover, card_art_width_value: width,
      card_art_height_value: height, card_art_palette_width_value: CardComponent::PALETTE[:width],
      card_art_palette_height_value: CardComponent::PALETTE[:height], card_art_fluid_value: true, card_art_legible_value: true }) do
      tag.canvas(width:, height:, class: "arena-card__canvas", data: { card_art_target: "canvas" })
    end
  end

  def arena_mark_text(event)
    case event.kind
    when :hit then "−#{event.amount}"
    when :points, :bonus, :overflow then "+#{event.amount}"
    when :draw then t("duels.arena.marks.drawn", count: event.amount)
    when :power, :upkeep then [ arena_power_name(event.face), ("+#{event.amount}" if event.amount.to_i.positive?) ].compact.join(" ")
    else { revive: "↺", summon: "✚", boost: "▲" }.fetch(event.kind, "")
    end
  end

  def arena_cover(face) = face.token ? vite_asset_path("images/duel-tokens/#{face.token.to_s.dasherize}.webp") : face.image_url

  def arena_card_label(face, attack:, defence:)
    t("duels.arena.card_label", title: arena_card_title(face), family: arena_family_name(face.family),
      rarity: t("duels.arena.rarities.#{face.rarity}"), cost: face.cost, attack:, defence:)
  end

  def arena_pile_layers(cards) = [ cards, 1 + ((cards + 3) / 4), 4 ].min

  def arena_track_classes(lead, goal)
    tens, units = (lead.abs * 100 / goal).clamp(0, 100).divmod(10)
    class_names("arena-track", "arena-track--tens-#{tens}", "arena-track--units-#{units}",
      "arena-track--ahead": lead.positive?, "arena-track--behind": lead.negative?)
  end

  def arena_back_image(back, size)
    image_tag vite_asset_path("images/pixel/#{back.asset}-#{size}.png"), alt: "", class: "arena-back"
  end

  private

  def arena_svg(paths, **attrs)
    tag.svg(paths.html_safe, viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": 2, "stroke-linecap": "round",
      "stroke-linejoin": "round", aria: { hidden: true }, focusable: false, **attrs)
  end
end
