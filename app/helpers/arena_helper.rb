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

  def arena_power_kind(face) = (POWER_KINDS.fetch(face.power) if face.power)

  def arena_family_weight(face)
    weight = Game::SeasonDuels.family_weight(face.rarity)
    weight if weight > 1
  end

  def arena_family_weight_text(face) = t("duels.arena.families.weight", family: arena_family_name(face.family))

  def arena_family_name(family) = t("duels.arena.families.#{family}.name")

  def arena_family_progress(family)
    family.tier.positive? ? t("duels.arena.families.level", level: family.tier) : "#{family.count}/#{family.tiers.first}"
  end

  def arena_family_chip_label(family)
    name = arena_family_name(family.family)
    return t("duels.arena.families.chip_on", family: name, level: family.tier, count: family.count) if family.tier.positive?

    t("duels.arena.families.chip", family: name, count: family.count, goal: family.tiers.first)
  end

  def arena_power_text(face)
    return t("duels.arena.powers.#{face.power}.text") if face.power

    t("duels.arena.tokens.summoned") if face.token
  end

  def arena_power_name(face) = (t("duels.arena.powers.#{face.power}.name") if face.power)

  def arena_weight_tip(face) = arena_tip(t("duels.arena.rarities.#{face.rarity}"), arena_family_weight_text(face))

  def arena_power_tip(face) = arena_tip(arena_power_name(face), arena_power_text(face))

  def arena_tip(title, text) = { tip: text, tip_title: title, tip_hover: true }

  def arena_token_art(token) = tag.span(image_tag(vite_asset_path("images/pixel/duel-token-#{token.to_s.dasherize}.svg"), alt: "", class: "arena-card__sprite"), class: "arena-card__art")

  def arena_art(face, size)
    return arena_token_art(face.token) if face.token

    width, height = ART_SIZE.fetch(size)
    cover = face.image_url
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
    when :points, :bonus, :plan, :overflow then "+#{event.amount}"
    when :draw then t("duels.arena.marks.drawn", count: event.amount)
    when :power, :upkeep then [ arena_power_name(event.face), ("+#{event.amount}" if event.amount.to_i.positive?) ].compact.join(" ")
    else { revive: "↺", summon: "✚", boost: "▲" }.fetch(event.kind, "")
    end
  end

  def arena_card_label(face, attack:, defence:)
    label = t("duels.arena.card_label", title: arena_card_title(face), family: arena_family_name(face.family),
      rarity: t("duels.arena.rarities.#{face.rarity}"), cost: face.cost, attack:, defence:)
    arena_family_weight(face) ? "#{label}. #{arena_family_weight_text(face)}" : label
  end

  def arena_track_classes(lead, goal)
    full = Game::SeasonDuels.goal
    tens, units = ([ lead.abs, goal ].min * 100 / full).divmod(10)
    class_names("arena-track", "arena-track--tens-#{tens}", "arena-track--units-#{units}",
      "arena-track--goal-#{goal * 10 / full}": goal < full, "arena-track--full": lead.abs >= goal,
      "arena-track--ahead": lead.positive?, "arena-track--behind": lead.negative?)
  end

  def arena_pip_classes(pip, left:, total:)
    class_names("arena-energy__pip", "arena-energy__pip--left": pip < left, "arena-energy__pip--spent": pip >= left && pip < total)
  end

  def arena_back_image(back, size)
    image_tag vite_asset_path("images/pixel/#{back.asset}-#{size}.png"), alt: "", class: "arena-back"
  end
end
