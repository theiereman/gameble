require_relative "game_sets"
require_relative "holdings"
require_relative "../../app/domains/game/test/support/deck_of"
require_relative "../../app/domains/game/test/support/arena_decks"

# Builds what a deck takes: editions a player holds, given duel values, and second editions of their games in a later season.
module Decks
  include GameSets
  include Holdings
  include DeckOf
  include ArenaDecks

  # `count` editions of a new published season, held by `player` and ranked; their card-season ids.
  def ranked_cards(player, count, quantity: 1, titles: nil)
    _season, ids = published_cards(count)
    titles&.each_with_index { |title, index| Catalog::CardText.where(card_id: card_of(ids[index])).update_all(title:) }
    hold_all(player, ids, quantity:)
    rank(ids)
    ids
  end

  # Another edition of each card-season's game in a new published season; its card-season ids.
  def second_editions(card_season_ids)
    season = Catalog::Season.create!(status: :published, number: Catalog::Season.next_number, published_at: Time.current)
    rows = Catalog::CardSeason.where(id: card_season_ids).order(:id).each_with_index.map do |first, index|
      { card_id: first.card_id, season_id: season.id, prestige_score: first.prestige_score, rating: first.rating,
        review_count: first.review_count, rarity: first.rarity, number: index + 1 }
    end
    Catalog::CardSeason.insert_all!(rows, returning: :id).rows.flatten
  end

  # Gives each card-season the duel values an edition with a review count has.
  def rank(card_season_ids)
    Catalog::CardSeason.where(id: card_season_ids).update_all(review_count: 1_000, duel_attack: 5, duel_defence: 3)
  end

  def give_duel_values(card_season_ids, attack:, defence:)
    Catalog::CardSeason.where(id: card_season_ids).update_all(duel_attack: attack, duel_defence: defence)
  end

  # The database allows duel values only beside a review count.
  def give_review_figures(card_season_id, count:, positive_percent: nil)
    values = count ? { review_count: count, rating: positive_percent } : { review_count: nil, duel_attack: nil, duel_defence: nil }
    Catalog::CardSeason.where(id: card_season_id).update_all(values)
  end

  def card_of(card_season_id) = Catalog::CardSeason.where(id: card_season_id).pick(:card_id)

  def ref_of(card_season_id)
    slug, number = Catalog::CardSeason.joins(:card, :season).where(id: card_season_id).pick("catalog_cards.slug", "catalog_seasons.number")
    "#{slug}:#{number}"
  end
end
