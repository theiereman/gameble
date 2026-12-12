module HeldPacksHelper
  def held_packs_html(held, player:, goals:)
    packs = held.values.compact
    return held if packs.empty?

    views = card_views_of(packs)
    held.to_h { |reserve, pack| [ reserve, pack && held_capsule_html(pack, player:, goals:, views:, reserve:) ] }
  end

  def held_pack_after_html(pack, player:, now:)
    held = Game::HeldPacks.after(player, pack, now:)
    held && held_capsule_html(held, player:, goals: GoalMarks.new(Game::GoalNeeds.call(player)), views: card_views_of([ held ]))
  end

  private
    def card_views_of(packs)
      Catalog::CardViews.call(packs.flat_map(&:card_season_ids).uniq, locale: I18n.locale)
    end

    def held_capsule_html(pack, player:, goals:, views:, reserve: nil)
      render partial: "boosters/held", formats: [ :html ],
        locals: { pack:, reserve:, cards: pack.card_season_ids.map { views.fetch(it) }, first_copies: Game::FirstCopies.before_opening(player, pack), goals:,
                  card_back: card_back_json(*Game::CardBackCatalog.active_with_season(player)), tier_counts: tier_counts_json(Game::HeldGames.by_rarity(player)) }
    end
end
