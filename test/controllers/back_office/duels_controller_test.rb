require "test_helper"
require_relative "../../support/hidden_back_office"
require_relative "../../support/steam_sign_in"

module BackOffice
  # How duels play per rules version, staff only: duels against players apart from practice duels.
  class DuelsControllerTest < ActionDispatch::IntegrationTest
    include HiddenBackOffice
    include SteamSignIn

    def finished_duel(ending:, result:, mode: "live", capsule: nil, rules_version: Game::ShootingRules.version, shots: [], staked: false)
      duel = Game::Duel.create!(state: "finished", result:, ending:, ended_at: Time.current, started_at: 1.hour.ago, first_caller: "challenger",
        rules_version:, mode:, capsule:, challenger_life: 3, opponent_life: 3, shooter: "challenger")
      players = [ accounts_players(:player), accounts_players(:moderator) ]
      players.zip(%w[challenger opponent]).each { |player, role| Game::DuelSeat.create!(duel:, role:, player_id: player.id, status: "left") }
      shots.each.with_index(1) { |shot, number| duel.shots.create!(number:, shooter: "challenger", challenger_life_after: 3, opponent_life_after: 3, **shot) }
      duel.stakes.create!(side: "challenger", card_season_id: Catalog::CardSeason.pick(:id), quantity: 1) if staked
      duel
    end

    def play_duels
      finished_duel(ending: "ko", result: "challenger", capsule: "granted", staked: true,
        shots: [ { passed: true }, { card_index: 0, target_index: 1, attack: 2, defence: 8, roll: 10, hit: true, damage: 1, riposte: 0 } ])
      finished_duel(ending: "own_riposte_ko", result: "opponent", shots: [ { card_index: 0, target_index: 1, attack: 5, defence: 5, roll: 90, hit: false, damage: 0, riposte: 1 } ])
      finished_duel(ending: "absence", result: "challenger", capsule: "already_won_today")
      finished_duel(ending: "ko", result: "challenger", mode: "practice")
    end

    def lanes_duel(result: "challenger", ending: "points", mode: "live", scores: [ 0, 0 ], revealed_turns: 4, placed: [], capsule: nil,
        staked: false, players: [ accounts_players(:player), accounts_players(:moderator) ])
      duel = Game::Duel.create!(state: "finished", result:, ending:, mode:, capsule:, revealed_turns:, ended_at: Time.current,
        started_at: 1.hour.ago, first_caller: "challenger", rules_version: current_version,
        turn_days: (1 if mode == "deferred"), **frozen_decks, challenger_score: scores.first, opponent_score: scores.last)
      players.zip(%w[challenger opponent]).each { |player, role| Game::DuelSeat.create!(duel:, role:, player_id: player.id, status: "left", mode:) }
      placed.each { |turn, role| duel.placements.create!(turn:, role:, position: 1) }
      duel.stakes.create!(side: "challenger", card_season_id: Catalog::CardSeason.pick(:id), quantity: 1) if staked
      duel
    end

    def current_version = Game::DuelBalance.versions.first

    def frozen_decks
      cards = Array.new(8) { { card_season_id: it + 1 } }
      order = cards.map { it[:card_season_id] }
      { challenger_cards: cards, opponent_cards: cards, challenger_draw_order: order, opponent_draw_order: order }
    end

    def every_seat_turn(turns) = (1..turns).to_a.product(%w[challenger opponent])

    def play_lanes_duels
      lanes_duel(scores: [ 20, 10 ], placed: every_seat_turn(4), capsule: "granted", staked: true)
      lanes_duel(result: "draw", scores: [ 5, 5 ], mode: "deferred", placed: every_seat_turn(4).drop(2))
      lanes_duel(ending: "absence", scores: [ 9, 0 ], revealed_turns: 2, placed: [ [ 1, "challenger" ], [ 2, "challenger" ], [ 3, "challenger" ] ])
      lanes_duel(ending: "removed", revealed_turns: 0)
      lanes_duel(mode: "practice", scores: [ 12, 4 ], placed: every_seat_turn(4))
      lanes_duel(mode: "practice", result: "opponent", scores: [ 0, 4 ], placed: every_seat_turn(4))
    end

    def figures(row, names) = names.flat_map { figure("[data-duel-figures=#{row}]", it) }

    def figure(row, name) = css_select("#{row} [data-duel-figure=#{name}]").map { it.text.strip }

    def written_statements(&request)
      statements = []
      record = ->(*, payload) { statements << payload[:sql] if payload[:sql].match?(/\A\s*(INSERT|UPDATE|DELETE)\b/i) }
      ActiveSupport::Notifications.subscribed(record, "sql.active_record", &request)
      statements
    end

    test "a moderator reads each lanes figure of the current rules, practice apart, without a write" do
      play_duels
      play_lanes_duels
      sign_in(accounts_players(:moderator))

      written = written_statements { get back_office_duels_path(locale: :en) }

      assert_response :success
      assert_empty written
      assert_select "[style]", false
      assert_select "#duel-version option[selected]", text: current_version.to_s
      shared = %w[finished draws mean_score mean_gap empty_turns absence_losses]
      assert_equal [ "4", "25%", "10.0", "5.0", "20%", "25%", "25%" ], figures("live", [ *shared, "staked" ])
      assert_equal [ "2", "0%", "5.0", "6.0", "0%", "0%", "50%" ], figures("practice", [ *shared, "bot_wins" ])
      assert_select "[data-duel-pairs]", text: "1 pairs have played; 1 duel capsules were granted, at most 1 to one pair."
      assert_select "[data-duel-regulars]", text: "Players with 5 finished duels against players: 0."
    end

    test "players count once they have five finished duels against players under the version" do
      4.times { lanes_duel }
      lanes_duel(mode: "practice")
      lanes_duel(players: [ accounts_players(:player), accounts_players(:administrator) ])
      sign_in(accounts_players(:moderator))

      get back_office_duels_path(locale: :en)

      assert_select "[data-duel-regulars]", text: "Players with 5 finished duels against players: 1."
    end

    test "a moderator reads each shot figure of the shooting rules, practice apart, without a write" do
      play_duels
      sign_in(accounts_players(:moderator))

      written = written_statements { get back_office_duels_path(locale: :en, version: Game::ShootingRules.version) }

      assert_response :success
      assert_empty written
      assert_select "[style]", false
      assert_select "[data-duel-regulars]", false
      assert_equal [ "3", "1.0", "33%", "33%", "67%", "0%", "0.3", "33%", "33%", "1 of 1" ],
        %w[finished shots_per_duel ko own_riposte_ko first_shooter_wins draws passed_turns absence_losses staked long_shots]
          .flat_map { figure("[data-duel-figures=live]", it) }
      assert_equal [ "1", "0.0", "100%" ], %w[finished shots_per_duel ko].flat_map { figure("[data-duel-figures=practice]", it) }
      assert_select "[data-duel-pairs]", text: "1 pairs have played; 1 duel capsules were granted, at most 1 to one pair."
    end

    test "an alpha duel is in no figure, and a version that is not a number falls back to the current rules" do
      Game::Duel.create!(state: "finished", result: "challenger", ended_at: Time.current, started_at: 1.hour.ago, first_caller: "challenger",
        challenger_cards: [], opponent_cards: [], challenger_draw_order: [], opponent_draw_order: [])
      sign_in(accounts_players(:moderator))

      get back_office_duels_path(locale: :en, version: "abc")

      assert_response :success
      assert_select "#duel-version option[selected]", text: current_version.to_s
      assert_select "[data-duel-empty=live]"
      assert_select "[data-duel-empty=practice]"
    end

    test "the back-office home links to it for a moderator" do
      sign_in(accounts_players(:moderator))

      get back_office_path(locale: :en)

      assert_select "a.office-tile[data-office-tile=duels][href='/en/back-office/duels'] svg.pixel-icon"
    end

    test "a player does not find it" do
      sign_in(accounts_players(:player))

      get back_office_duels_path(locale: :en)

      assert_unknown_address
    end
  end
end
