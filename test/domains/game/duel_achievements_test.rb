require "test_helper"

# The ten duel achievements read finished version-2 duels, their seats and their shots; practice duels and version-1 duels count for none.
class Game::DuelAchievementsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  COMMON = "common".freeze
  LEGENDARY = "legendary".freeze

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @challenger_card, @opponent_card = Catalog::CardSeason.order(:id).limit(2).pluck(:id)
    Catalog::CardSeason.where(id: [ @challenger_card, @opponent_card ]).update_all(rarity: COMMON)
  end

  def progress(metric, player = @lea) = Game::AchievementProgress.call(player, [ metric ]).fetch(metric)

  def cards(card_season_id) = [ { card_season_id:, attack: 5, defence: 3 } ]

  def recipe_deck(player, recipe)
    Game::Deck.create!(player_id: player.id, token: SecureRandom.hex(8), name: "#{recipe} #{SecureRandom.hex(2)}", recipe:)
  end

  # A finished duel between the two; `lives` are the final lives of the challenger and the opponent, the challenger shooting first.
  def finished_duel(challenger: @lea, opponent: @hugo, result: "challenger", lives: [ 5, 0 ], ending: "ko", version: 2, mode: "deferred",
    challenger_deck: nil, hits: [])
    duel = Game::Duel.create!(state: "challenged", rules_version: version, mode:, shot_days: (1 if mode == "deferred" && version == 2),
      challenger_cards: cards(@challenger_card), opponent_cards: cards(@opponent_card))
    duel.update_columns(state: "finished", result:, ending:, ended_at: Time.current, started_at: Time.current, first_caller: "challenger", challenger_draw_order: [ 1 ], opponent_draw_order: [ 1 ],
      shooter: (version == 2 ? "challenger" : nil), challenger_life: lives.first, opponent_life: lives.last)
    Game::DuelSeat.create!(duel:, role: "challenger", player_id: challenger.id, status: "left", deck_token: challenger_deck&.token)
    Game::DuelSeat.create!(duel:, role: "opponent", player_id: opponent.id, status: "left")
    hits.each.with_index(1) { |shooter, number| shot(duel, number, shooter) }
    duel
  end

  def shot(duel, number, shooter)
    Game::DuelShot.create!(duel:, number:, shooter:, card_index: 0, target_index: 0, attack: 5, defence: 3, roll: 10, hit: true, damage: 2, riposte: 0,
      challenger_life_after: 5, opponent_life_after: 5)
  end

  test "the catalogue lists the ten duel achievements with their thresholds, and the metrics they read" do
    expected = [
      [ :first_dispute_settled_amicably, :duels_finished, 1 ], [ :competitive_advantage_observed, :duels_won, 1 ],
      [ :dominant_position, :duels_won, 10 ], [ :abuse_of_dominant_position, :duels_won, 50 ], [ :de_facto_monopoly, :duels_won, 100 ],
      [ :valuation_error, :common_beats_legendary_shots, 1 ], [ :merger_by_absorption, :shutout_duels, 1 ],
      [ :settled_at_the_margin, :last_life_wins, 1 ], [ :client_base_diversification, :distinct_duel_opponents, 5 ],
      [ :certified_versatility, :distinct_recipes_won, 3 ]
    ]

    assert_equal expected, Game::Achievements::CATALOGUE.last(10).map { [ it.key, it.metric, it.threshold ] }
    assert expected.all? { Game::AchievementProgress::METRICS.include?(it[1]) }
    assert_equal Game::Achievements::CATALOGUE, Game::Achievements.offered
  end

  test "a finished duel counts for both seats, a duel still on, a practice duel and a version-1 duel do not" do
    finished_duel(result: "draw", ending: "life")
    finished_duel(mode: "practice")
    finished_duel(version: 1, lives: [ nil, nil ], ending: nil)
    Game::Duel.create!(state: "challenged", rules_version: 2, mode: "deferred", shot_days: 1)

    assert_equal [ 1, 1, 0, 0 ], [ progress(:duels_finished), progress(:duels_finished, @hugo), progress(:duels_won), progress(:duels_won, @hugo) ]
  end

  test "a win counts for the winner's seat only" do
    finished_duel

    assert_equal [ 1, 0 ], [ progress(:duels_won), progress(:duels_won, @hugo) ]
  end

  test "a duel won with the starting life counts as won without losing a life, a duel won after a hit or by absence does not" do
    finished_duel(lives: [ 21, 0 ])
    finished_duel(lives: [ 22, 0 ], ending: "absence")

    assert_equal [ 0, 0 ], [ progress(:shutout_duels), progress(:shutout_duels, @hugo) ]

    finished_duel(lives: [ 22, 0 ])
    finished_duel(result: "opponent", lives: [ 0, 21 ])

    assert_equal [ 1, 1 ], [ progress(:shutout_duels), progress(:shutout_duels, @hugo) ]
  end

  test "a win with one life left counts, a win with more life, a loss and a win by removal do not" do
    finished_duel(lives: [ 2, 0 ])
    finished_duel(result: "opponent", lives: [ 1, 0 ])
    finished_duel(lives: [ 1, 0 ], ending: "removed")

    assert_equal [ 0, 0 ], [ progress(:last_life_wins), progress(:last_life_wins, @hugo) ]

    finished_duel(lives: [ 1, 0 ], ending: "life")

    assert_equal [ 1, 0 ], [ progress(:last_life_wins), progress(:last_life_wins, @hugo) ]
  end

  test "five distinct friends count once each, however many duels they played" do
    friends = Array.new(5) { Accounts::Player.create!(steam_id: "7656119796043#{(9000 + it)}") }
    friends.each { finished_duel(opponent: it, result: "draw", ending: "life") }
    finished_duel(opponent: friends.first)

    assert_equal [ 5, 1 ], [ progress(:distinct_duel_opponents), progress(:distinct_duel_opponents, friends.first) ]
  end

  test "opponents who deleted their account count as one opponent together" do
    friends = Array.new(3) { Accounts::Player.create!(steam_id: "7656119796044#{(9000 + it)}") }
    friends.each { finished_duel(opponent: it, result: "draw", ending: "life") }
    assert_equal 3, progress(:distinct_duel_opponents)

    Game::DuelSeat.where(player_id: friends.first(2).map(&:id)).update_all(player_id: nil)

    assert_equal 2, progress(:distinct_duel_opponents)
  end

  test "a hit of a Common card on a Legendary card counts for the shooter, a miss or another pairing does not" do
    Catalog::CardSeason.where(id: @opponent_card).update_all(rarity: LEGENDARY)
    finished_duel(hits: %w[challenger opponent])

    assert_equal [ 1, 0 ], [ progress(:common_beats_legendary_shots), progress(:common_beats_legendary_shots, @hugo) ]

    Game::DuelShot.update_all(hit: false, damage: 0, riposte: 2)
    assert_equal 0, progress(:common_beats_legendary_shots)

    Game::DuelShot.update_all(hit: true)
    Catalog::CardSeason.where(id: @opponent_card).update_all(rarity: COMMON)
    assert_equal 0, progress(:common_beats_legendary_shots)
  end

  test "the game decks won with count once per recipe, a deck with no recipe and a loss count for none" do
    finished_duel(challenger_deck: recipe_deck(@lea, "stars"))
    finished_duel(challenger_deck: recipe_deck(@lea, "stars"))
    finished_duel(challenger_deck: recipe_deck(@lea, nil))
    finished_duel(result: "opponent", challenger_deck: recipe_deck(@lea, "cults"))

    assert_equal 1, progress(:distinct_recipes_won)

    finished_duel(challenger_deck: recipe_deck(@lea, "cults"))
    finished_duel(challenger_deck: recipe_deck(@lea, "balanced"))

    assert_equal 3, progress(:distinct_recipes_won)
  end

  test "a finished duel runs an achievement job for both seats" do
    duel = finished_duel

    assert_enqueued_jobs 2, only: Game::GrantAchievementsJob do
      Rails.configuration.event_store.publish(Game::DuelFinished.new(data: { duel_id: duel.id, challenger_id: @lea.id, opponent_id: @hugo.id }))
    end
  end

  test "50 wins grant Abuse of Dominant Position, which unlocks the Duelliste back" do
    assert_equal [ :achievement, "abuse_of_dominant_position" ], Game::CardBacks.find("duelliste").unlock.to_h.values_at(:kind, :target)

    50.times { finished_duel }
    Game::GrantAchievementsJob.grant(@lea)

    assert_includes unlocked(@lea), "abuse_of_dominant_position"
  end

  def unlocked(player) = Game::AchievementUnlock.where(player_id: player.id).order(:id).pluck(:achievement)
end
