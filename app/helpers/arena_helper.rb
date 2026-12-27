module ArenaHelper
  ART_SIZE = { hand: [ 64, 62 ], slot: [ 78, 83 ], deck: [ 66, 65 ] }.freeze

  POWER_KINDS = {
    summon: %i[squad titan companions army anthill colony duo horde],
    damage: %i[ace breach overwatch escape dash],
    gain: %i[cultural_victory expansion harvest roller_coaster elden_lord],
    ward: %i[endurance infirmary remedy puppeteer second_life death_loop]
  }.flat_map { |kind, powers| powers.map { [ it, kind ] } }.to_h.freeze

  def arena_family_icon(family) = image_tag(vite_asset_path("images/pixel/family-#{family}.svg"), alt: "", class: "arena-icon arena-icon--family")

  def arena_lock_icon = pixel_icon("duel-lock", class: "arena-slot__padlock")

  def arena_opening_turn(turn)
    safe_join([ tag.span(t("duels.arena.turn", number: turn), class: "arena-slot__turn"), tag.span(t("duels.arena.turn_short", number: turn), class: "arena-slot__turn arena-slot__turn--short") ])
  end

  def arena_edge_arrow(edge) = tag.span(class: "arena-slot__aim arena-slot__aim--#{edge}", aria: { hidden: true })

  def native_arena? = hotwire_native_app? && app_bridge_components.include?("arena")

  def arena_card_title(face) = face.token ? t("duels.arena.tokens.#{face.token}") : face.title

  def arena_card_genre(face) = (genre = face.printed&.genre) ? SetLabel.genre(genre) : arena_family_name(face.family)

  def arena_rarity_tier(face) = Game::SeasonDuels.rarities.index(face.rarity) + 1

  def arena_power_kind(face)
    return POWER_KINDS.fetch(face.power) if face.power

    :link if face.rarity == :rare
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

  def arena_track_classes(lead, goal)
    tens, units = (lead.abs * 100 / goal).clamp(0, 100).divmod(10)
    class_names("arena-track", "arena-track--tens-#{tens}", "arena-track--units-#{units}",
      "arena-track--ahead": lead.positive?, "arena-track--behind": lead.negative?)
  end

  def arena_pip_classes(pip, left:, total:)
    class_names("arena-energy__pip", "arena-energy__pip--left": pip < left, "arena-energy__pip--spent": pip >= left && pip < total)
  end

  def arena_back_image(back, size)
    image_tag vite_asset_path("images/pixel/#{back.asset}-#{size}.png"), alt: "", class: "arena-back"
  end
end
