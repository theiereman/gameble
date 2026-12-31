require "test_helper"

# The ten duel achievements read finished duels since the beta; practice and version-1 duels count for none.
class Game::DuelAchievementsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @card_ids = Catalog::CardSeason.order(:id).limit(2).pluck(:id)
    Catalog::CardSeason.where(id: @card_ids).update_all(rarity: "common")
  end

  def progress(metric, player = @lea) = Game::AchievementProgress.call(player, [ metric ]).fetch(metric)

  def cards(card_season_ids) = Array.new(8) { { card_season_id: card_season_ids[it % card_season_ids.size], attack: 3, defence: 2 } }

  def seated(duel, challenger, opponent, recipe)
    Game::DuelSeat.create!(duel:, role: "challenger", player_id: challenger.id, status: "left", recipe:)
    Game::DuelSeat.create!(duel:, role: "opponent", player_id: opponent.id, status: "left")
    duel
  end

  # A finished lanes duel; the scores and the cards out are the challenger's then the opponent's.
  def lanes_duel(challenger: @lea, opponent: @hugo, result: "challenger", scores: [ 9, 4 ], cards_out: [ 1, 1 ], ending: "points",
    mode: "live", recipe: nil, deck: @card_ids)
    duel = Game::Duel.create!(state: "challenged", rules_version: 3, mode:, challenger_cards: cards(deck), opponent_cards: cards(@card_ids))
    duel.update_columns(state: "finished", result:, ending:, ended_at: Time.current, started_at: Time.current,
      challenger_draw_order: (0..7).to_a, opponent_draw_order: (0..7).to_a, challenger_score: scores.first, opponent_score: scores.last,
      challenger_cards_out: cards_out.first, opponent_cards_out: cards_out.last)
    seated(duel, challenger, opponent, recipe)
  end

  def season_duel(scores: [ 140, 30 ], ending: "points", rarities: %w[common], deck_token: nil)
    duel = lanes_duel(scores:)
    cards = Array.new(15) { { appid: it, card_id: nil, rarity: rarities[it % rarities.size], attack: 1, defence: 1 } }
    duel.update_columns(rules_version: 4, ending:, challenger_cards: cards, opponent_cards: cards, challenger_draw_order: (0..14).to_a, opponent_draw_order: (0..14).to_a)
    duel.seats.find_by!(role: "challenger").update_columns(deck_token:)
    duel
  end

  def shooting_duel(challenger: @lea, opponent: @hugo, result: "challenger", ending: "life", mode: "live")
    duel = Game::Duel.create!(state: "challenged", rules_version: 2, mode:, challenger_cards: cards(@card_ids), opponent_cards: cards(@card_ids))
    duel.update_columns(state: "finished", result:, ending:, ended_at: Time.current, started_at: Time.current, first_caller: "challenger")
    seated(duel, challenger, opponent, nil)
  end

  def round_duel
    duel = Game::Duel.create!(state: "challenged", rules_version: 1, mode: "live", challenger_cards: cards(@card_ids), opponent_cards: cards(@card_ids))
    duel.update_columns(state: "finished", result: "challenger", ended_at: Time.current, started_at: Time.current, first_caller: "challenger",
      challenger_draw_order: [ 1 ], opponent_draw_order: [ 1 ])
    seated(duel, @lea, @hugo, nil)
  end

  def restated_progress(player = @lea)
    %i[humble_deck_duel_wins untouched_duel_wins one_point_duel_wins].map { progress(it, player) }
  end

  test "the catalogue lists the ten duel achievements with their thresholds, all of them offered" do
    expected = [
      [ :first_dispute_settled_amicably, :duels_finished, 1 ], [ :competitive_advantage_observed, :duels_won, 1 ],
      [ :dominant_position, :duels_won, 10 ], [ :abuse_of_dominant_position, :duels_won, 50 ], [ :de_facto_monopoly, :duels_won, 100 ],
      [ :valuation_error, :humble_deck_duel_wins, 1 ], [ :merger_by_absorption, :untouched_duel_wins, 1 ],
      [ :settled_at_the_margin, :one_point_duel_wins, 1 ], [ :client_base_diversification, :distinct_duel_opponents, 5 ],
      [ :certified_versatility, :game_decks_duel_wins, 3 ]
    ]

    assert_equal expected, Game::Achievements::CATALOGUE.last(10).map { [ it.key, it.metric, it.threshold ] }
    assert expected.all? { Game::AchievementProgress::METRICS.include?(it[1]) }
    assert_equal Game::Achievements::CATALOGUE, Game::Achievements.offered
    assert_equal expected.map(&:first), Game::Achievements::DUELS.map(&:key)
  end

  test "shooting and lanes duels count since the beta for both seats, practice, version-1 and open duels do not" do
    shooting_duel
    lanes_duel(result: "draw", scores: [ 4, 4 ])
    lanes_duel(mode: "practice")
    round_duel

    assert_equal [ 2, 2, 1, 0 ], [ progress(:duels_finished), progress(:duels_finished, @hugo), progress(:duels_won), progress(:duels_won, @hugo) ]
  end

  test "a win with none of the winner's cards out counts, whatever the loser lost" do
    lanes_duel(cards_out: [ 1, 0 ])
    lanes_duel(cards_out: [ 0, 0 ], ending: "absence")
    lanes_duel(cards_out: [ 0, 0 ], mode: "practice")
    shooting_duel

    assert_equal [ 0, 0 ], [ progress(:untouched_duel_wins), progress(:untouched_duel_wins, @hugo) ]

    lanes_duel(cards_out: [ 0, 3 ])
    lanes_duel(result: "opponent", scores: [ 2, 8 ], cards_out: [ 2, 0 ])

    assert_equal [ 1, 1 ], [ progress(:untouched_duel_wins), progress(:untouched_duel_wins, @hugo) ]
  end

  test "a win by one point counts for the winner only" do
    lanes_duel(scores: [ 6, 4 ])
    lanes_duel(scores: [ 5, 4 ], ending: "removed")
    lanes_duel(scores: [ 5, 4 ], mode: "practice")
    shooting_duel

    assert_equal 0, progress(:one_point_duel_wins)

    lanes_duel(scores: [ 5, 4 ])

    assert_equal [ 1, 0 ], [ progress(:one_point_duel_wins), progress(:one_point_duel_wins, @hugo) ]
  end

  test "a win with a deck of Common and Uncommon cards only counts, one rarer card or a win by absence does not" do
    common, rare = @card_ids
    Catalog::CardSeason.where(id: rare).update_all(rarity: "rare")
    lanes_duel(deck: @card_ids)
    lanes_duel(deck: [ common ], ending: "absence")
    lanes_duel(deck: [ common ], mode: "practice")
    shooting_duel

    assert_equal 0, progress(:humble_deck_duel_wins)

    Catalog::CardSeason.where(id: rare).update_all(rarity: "uncommon")

    assert_equal 1, progress(:humble_deck_duel_wins)

    lanes_duel(deck: [ common ])

    assert_equal [ 2, 0 ], [ progress(:humble_deck_duel_wins), progress(:humble_deck_duel_wins, @hugo) ]
  end

  test "each game deck counts once when it has won, by absence included" do
    lanes_duel(recipe: "stars")
    lanes_duel(recipe: "stars")
    lanes_duel(recipe: "cults", ending: "absence")
    lanes_duel(recipe: "balanced", result: "opponent")
    lanes_duel(recipe: "balanced", mode: "practice")
    lanes_duel

    assert_equal [ 2, 0 ], [ progress(:game_decks_duel_wins), progress(:game_decks_duel_wins, @hugo) ]

    lanes_duel(recipe: "balanced")

    assert_equal 3, progress(:game_decks_duel_wins)
  end

  test "a season duel counts as humble by the rarities of its deck, and as settled at the margin up to ten points" do
    season_duel(rarities: %w[common rare])
    season_duel(scores: [ 31, 20 ], ending: "spent", rarities: %w[rare])
    assert_equal [ 0, 0 ], [ progress(:humble_deck_duel_wins), progress(:one_point_duel_wins) ]

    season_duel(scores: [ 30, 20 ], ending: "spent", rarities: %w[common uncommon])
    assert_equal [ 1, 1 ], [ progress(:humble_deck_duel_wins), progress(:one_point_duel_wins) ]
  end

  test "each loadout counts once when it has won, a deck of the player's own does not" do
    %w[loadout-assault loadout-assault loadout-shelter own].each { season_duel(deck_token: it) }

    assert_equal 2, progress(:game_decks_duel_wins)
  end

  test "a duel played out counts for the missions, whether a side filled the bar or both ran dry" do
    %w[points spent absence removed].each { season_duel(ending: it) }

    assert_equal %w[points spent], Game::Duel.against_players.played_out_by(@lea.id).pluck(:ending).sort
  end

  test "five distinct friends count once each, however many duels they played" do
    friends = Array.new(5) { Accounts::Player.create!(steam_id: "7656119796043#{(9000 + it)}") }
    friends.each { lanes_duel(opponent: it, result: "draw") }
    shooting_duel(opponent: friends.first)

    assert_equal [ 5, 1 ], [ progress(:distinct_duel_opponents), progress(:distinct_duel_opponents, friends.first) ]
  end

  test "opponents who deleted their account count as one opponent together" do
    friends = Array.new(3) { Accounts::Player.create!(steam_id: "7656119796044#{(9000 + it)}") }
    friends.each { lanes_duel(opponent: it, result: "draw") }
    assert_equal 3, progress(:distinct_duel_opponents)

    Game::DuelSeat.where(player_id: friends.first(2).map(&:id)).update_all(player_id: nil)

    assert_equal 2, progress(:distinct_duel_opponents)
  end

  test "an alpha duel earns no duel achievement" do
    round_duel

    assert_equal [ 0, 0, 0, 0 ], [ :duels_finished, :duels_won, :distinct_duel_opponents, :game_decks_duel_wins ].map { progress(it) }
    assert_equal [ 0, 0, 0 ], restated_progress
  end

  test "a finished duel runs an achievement job for both seats" do
    duel = lanes_duel

    assert_enqueued_jobs 2, only: Game::GrantAchievementsJob do
      Rails.configuration.event_store.publish(Game::DuelFinished.new(data: { duel_id: duel.id, challenger_id: @lea.id, opponent_id: @hugo.id }))
    end
  end

  test "the ten are earned from duels" do
    friends = Array.new(5) { Accounts::Player.create!(steam_id: "7656119796045#{(9000 + it)}") }
    100.times { lanes_duel(opponent: friends[it % 5], scores: [ 5, 4 ], cards_out: [ 0, 2 ], recipe: %w[stars cults balanced][it % 3]) }

    Game::GrantAchievementsJob.grant(@lea)

    assert_equal duel_keys.sort, (unlocked(@lea) & duel_keys).sort
  end

  test "the backfill grants what shooting wins hold without a toast, and 50 wins show the Duelliste back unlocked" do
    50.times { shooting_duel }

    Game::BackfillAchievementsJob.perform_now

    assert_includes unlocked(@lea), "abuse_of_dominant_position"
    assert_empty Game::AchievementUnlock.unclaimed.where(player_id: @lea.id)
    assert_includes Game::CardBackShelf.call(@lea).map(&:key), "duelliste"
    assert_equal [ :achievement, "abuse_of_dominant_position" ], Game::CardBackCatalog.find("duelliste").unlock.to_h.values_at(:kind, :target)
  end

  def duel_keys = Game::Achievements::DUELS.map { it.key.to_s }

  def unlocked(player) = Game::AchievementUnlock.where(player_id: player.id).order(:id).pluck(:achievement)
end
