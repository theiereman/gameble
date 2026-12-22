module ArenaHelper
  ART_SIZE = { hand: [ 44, 40 ], slot: [ 44, 40 ], deck: [ 40, 36 ] }.freeze
  SHARDS = 12

  FAMILY_PATHS = {
    fps: '<circle cx="12" cy="12" r="7"/><path d="M12 2v6M12 16v6M2 12h6M16 12h6"/>',
    rpg: '<path d="M12 2l8 3v6c0 5-3.5 9-8 11-4.5-2-8-6-8-11V5z"/>',
    strategy: '<path d="M5 21h14M7 21l1-6h8l1 6M9 15V9h6v6M8 9l-1-5 3 2 2-3 2 3 3-2-1 5"/>',
    survival: '<path d="M12 3c3 4 5 6 5 10a5 5 0 0 1-10 0c0-2 1-3 2-4 0 2 1 3 2 3 0-3-1-5 1-9z"/><path d="M4 21h16"/>',
    management: '<rect x="3" y="14" width="8" height="7"/><rect x="13" y="14" width="8" height="7"/><rect x="8" y="7" width="8" height="7"/><path d="M12 2v5"/>',
    arcade: '<rect x="3" y="9" width="18" height="10" rx="3"/><path d="M8 12v4M6 14h4"/><circle cx="16" cy="13" r="1"/><circle cx="18" cy="15" r="1"/><path d="M12 9V4"/>'
  }.freeze

  LOCK_PATH = '<rect x="5" y="11" width="14" height="10"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/>'

  ARROW_PATHS = { up_right: "M7 17 17 7M9 7h8v8", up_left: "M17 17 7 7M15 7H7v8", down_right: "M7 7l10 10M17 9v8H9", down_left: "M17 7 7 17M7 9v8h8" }.freeze

  def arena_family_icon(family, **attrs) = arena_svg(FAMILY_PATHS.fetch(family.to_sym), class: [ "arena-icon", "arena-icon--#{family}", attrs[:class] ])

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
    return arena_token_art(face.token) if face.token
    return tag.span(arena_family_icon(face.family), class: "arena-card__art arena-card__art--icon") if face.image_url.blank?

    tag.span(class: "arena-card__art", data: { controller: "card-art", card_art_url_value: face.image_url, card_art_width_value: width,
      card_art_height_value: height, card_art_palette_width_value: CardComponent::PALETTE[:width],
      card_art_palette_height_value: CardComponent::PALETTE[:height], card_art_fluid_value: true, card_art_whole_value: true }) do
      tag.canvas(width:, height:, class: "arena-card__canvas", data: { card_art_target: "canvas" })
    end
  end

  def arena_mark_text(event)
    case event.kind
    when :hit then "−#{event.amount}"
    when :points, :bonus then "+#{event.amount}"
    when :draw then t("duels.arena.marks.drawn", count: event.amount)
    when :power, :upkeep then [ arena_power_name(event.face), ("+#{event.amount}" if event.amount.to_i.positive?) ].compact.join(" ")
    else { revive: "↺", summon: "✚", boost: "▲" }.fetch(event.kind, "")
    end
  end

  def arena_token_art(token)
    tag.span(class: "arena-card__art arena-card__art--token") do
      image_tag vite_asset_path("images/pixel/token-#{token.to_s.dasherize}.svg"), alt: "", class: "arena-card__portrait"
    end
  end

  def arena_card_label(face, attack:, defence:)
    t("duels.arena.card_label", title: arena_card_title(face), family: arena_family_name(face.family),
      rarity: t("duels.arena.rarities.#{face.rarity}"), cost: face.cost, attack:, defence:)
  end

  def arena_pile_layers(cards) = [ cards, 1 + ((cards + 3) / 4), 4 ].min

  def arena_back_image(back, size)
    image_tag vite_asset_path("images/pixel/#{back.asset}-#{size}.png"), alt: "", class: "arena-back"
  end

  private

  def arena_svg(paths, **attrs)
    tag.svg(paths.html_safe, viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": 2, "stroke-linecap": "round",
      "stroke-linejoin": "round", aria: { hidden: true }, focusable: false, **attrs)
  end
end
