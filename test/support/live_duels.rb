require_relative "decks"
require_relative "duels"
require_relative "presences"
require_relative "../../app/domains/game/test/support/lanes_in_force"

# Builds alpha duels in the database from their models: two friends with a complete deck each, an active duel between
# them, and rounds played by fixed moves.
module LiveDuels
  include LanesInForce
  include Decks
  include Duels

  LETTERS = ("A".."L").to_a.freeze

  def befriend_online(first, second)
    low, high = [ first.id, second.id ].minmax
    Presences.open(first, second)
    Game::Friendship.create!(low_player_id: low, high_player_id: high)
  end

  # Twelve ranked editions held by `player`, titled "<prefix> card A" to "L", in a deck named "<prefix> deck" that
  # reserves its copy of each, as adding them one by one would; the deck.
  def complete_deck(player, prefix)
    ids = ranked_cards(player, 12, titles: LETTERS.map { "#{prefix} card #{it}" })
    Catalog::CardSeason.where(id: ids).update_all(duel_attack: 3, duel_defence: 2)
    add_a_card_of_each_other_tier(Catalog::CardSeason.find(ids.first).season)
    deck = new_deck(player, name: "#{prefix} deck")
    allow_version_one_decks
    ids.each.with_index(1) { |card_season_id, slot| Game::DeckCard.create!(deck:, slot:, card_season_id:, card_id: card_of(card_season_id)) }
    Game::Holding.where(player_id: player.id, card_season_id: ids).update_all(reserved: 1)
    deck
  end

  # A version-1 deck holds twelve cards; the eight-slot check of version 2 goes within the test's transaction.
  def allow_version_one_decks
    Game::DeckCard.connection.execute("ALTER TABLE game_deck_cards DROP CONSTRAINT IF EXISTS game_deck_cards_eight_slots_check")
  end

  # The decks' season holds only Commune cards: a card of each other tier lets a capsule be drawn from it.
  def add_a_card_of_each_other_tier(season)
    Catalog::Rarity::TIERS.keys.drop(1).each do |tier|
      prefix = "tier-#{tier}-#{SecureRandom.hex(3)}"
      seed_card_seasons([ 0.1 ], season:, prefix:)
      rate(Catalog::CardSeason.where(season_id: season.id, card_id: Catalog::Card.where("slug LIKE ?", "#{prefix}-%").select(:id)), tier)
    end
  end

  # An active alpha duel between the two players, each with their first deck's cards as frozen cards; the duel.
  def start_duel(challenger, opponent)
    duel = active_duel(challenger: frozen_deck_of(challenger), opponent: frozen_deck_of(opponent))
    duel.save!
    { "challenger" => challenger, "opponent" => opponent }.each do |role, player|
      Game::DuelSeat.create!(duel:, role:, player_id: player.id, status: "seated")
    end
    duel
  end

  def frozen_deck_of(player)
    deck = Game::Deck.where(player_id: player.id).order(:created_at, :id).first
    Game::DeckCard.where(deck_id: deck.id).order(:slot).pluck(:card_season_id).each_with_index.map { |id, index| duel_card(id, number: index + 1) }
  end

  def rules_of(duel) = Game::DuelRules.new(duel, duel.rounds.to_a)

  # Plays the next round with the caller's first card in hand, the first stat it has left and the answerer's first card
  # in hand, and finishes the duel after the tenth; the duel.
  def play_round(duel)
    duel = Game::Duel.find(duel.id)
    rules = rules_of(duel)
    lock_call(duel, rules.hand(rules.caller).first.card_season_id, rules.stats_left(rules.caller).first, :high).save!
    duel.reload
    answer_call(duel, rules_of(duel).hand(rules_of(duel).answerer).first.card_season_id).save!
    settle(Game::Duel.find(duel.id))
  end

  def settle(duel)
    rules = rules_of(duel)
    totals = { challenger_score: rules.scores[:challenger], opponent_score: rules.scores[:opponent],
      challenger_margin: rules.margins[:challenger], opponent_margin: rules.margins[:opponent], move_number: duel.move_number + 1 }
    finish = rules.finished? ? { state: "finished", result: rules.result.to_s, ended_at: Time.current } : {}
    duel.update!(**totals, **finish)
    duel.seats.each { it.update!(status: "left") } if rules.finished?
    duel
  end
end
