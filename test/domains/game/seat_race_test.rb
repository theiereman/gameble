require "test_helper"
require_relative "../../../app/domains/game/test/support/service_grades"
require_relative "../../support/market"
require_relative "../../support/duels"
require_relative "../../../app/domains/game/test/support/game_trades"
require_relative "../../../app/domains/game/test/support/discoveries"
require_relative "../../../app/domains/game/test/support/set_tiers"
require_relative "../../../app/domains/accounts/test/support/player_records"
require_relative "../../../app/domains/market/test/support/market_wallets"

class Game::SeatRaceTest < ActiveSupport::TestCase
  include ServiceGrades
  include MarketSettings
  include Duels
  include GameTrades
  include Discoveries
  include SetTiers
  include PlayerRecords
  include MarketWallets

  setup do
    @member = accounts_players(:player)
    @other = accounts_players(:moderator)
    @to = Time.current.change(usec: 0)
    @from = @to - 10.days
  end

  def race = Game::SeatRace.call(from: @from, to: @to)

  def seat_candidate(player, *services, grade: 3)
    claim_bonus_days(player, 1)
    services.each { give_grade!(player, it, grade) }
  end

  def complete_set(player, at:, tier: "complete")
    complete_sets(player, 1, first: set_tier_count + 900_000, reached_at: at, tier:)
  end

  def accept_trade(proposer, recipient, at:, status: "accepted")
    create_trade_row!(proposer, recipient, status:, proposed_at: at, closed_at: at, expires_at: at + 1.day)
  end

  def finish_duel(player, at:, practice: false, rules_version: 3)
    duel = active_duel
    duel.update!(state: "finished", result: "draw", ended_at: at, mode: practice ? "practice" : "live")
    duel.update_columns(rules_version:, ending: ("points" if rules_version > 1))
    seat_challenger!(duel, player)
  end

  def lapse_duel(player, at:)
    duel = active_duel
    duel.assign_attributes(state: "lapsed", ended_at: at, started_at: nil, first_caller: nil, challenger_cards: nil, opponent_cards: nil,
      challenger_draw_order: nil, opponent_draw_order: nil)
    duel.save!(validate: false)
    seat_challenger!(duel, player)
  end

  def standing(player, service) = race.fetch(service).find { it.player_id == player.id }

  def record_history
    inside = @to - 2.days
    complete_set(@member, at: @from)
    complete_set(@member, at: inside)
    complete_set(@member, at: @from - 1.second)
    complete_set(@member, at: @to)
    complete_set(@member, at: inside, tier: "gold")
    settings = open_market!
    { "sale" => [ 100, 0 ], "purchase" => [ -40, -10 ], "mint" => [ 7, 3 ], "commission" => [ -5, 0 ] }.each do |kind, (available, committed)|
      ledger_line!(@member, kind, available:, committed:, settings:, at: inside)
    end
    ledger_line!(@member, "mint", available: 7, settings:, at: @from - 1.day)
    accept_trade(@member, @other, at: inside)
    accept_trade(@other, @member, at: inside - 1.day)
    accept_trade(@member, @other, at: @from - 1.day)
    accept_trade(@member, @other, at: inside, status: "declined")
    reassign_discovery!(catalog_card_seasons(:portal_one).id, @member, at: inside)
    reassign_discovery!(catalog_card_seasons(:rare_card_one).id, @member, at: @from - 1.day)
    finish_duel(@member, at: inside)
    finish_duel(@member, at: inside, practice: true)
    finish_duel(@member, at: inside, rules_version: 1)
    finish_duel(@member, at: @from - 1.day)
    lapse_duel(@member, at: inside)
  end

  test "counts each service's figure inside the window by its own timestamp" do
    seat_candidate(@member, *Game::Services::KEYS)
    seat_candidate(@other)
    inside = @to - 2.days
    record_history

    figures = Game::Services::KEYS.to_h { [ it, standing(@member, it)&.figure ] }

    assert_equal({ "archives" => 2, "bourse" => 160, "exchanges" => 2, "exploration" => 1, "strategy" => 1 }, figures)
    assert_equal inside, standing(@member, "archives").last_counted_at
    assert_equal inside, standing(@member, "exchanges").last_counted_at
    assert_nil standing(@other, "exchanges")
  end

  test "with no lower bound, counts from the start" do
    seat_candidate(@member, "archives")
    complete_set(@member, at: 3.years.ago)

    assert_equal 1, Game::SeatRace.call(from: nil, to: @to).fetch("archives").sole.figure
  end

  test "only active members of grade 3 or more with a figure of at least 1 are candidates" do
    inside = @to - 1.day
    seat_candidate(@member, "archives")
    seat_candidate(@other, "archives", grade: 2)
    inactive = accounts_players(:administrator)
    give_grade!(inactive, "archives", 4)
    claim_bonus_days(inactive, 1, last: 31.days.ago.utc.to_date)
    banned = accounts_players(:banned)
    seat_candidate(banned, "archives")
    bot = create_player(bot_of_id: @member.id, persona_name: "Bot", visibility: "private")
    seat_candidate(bot, "archives")
    deleted = create_player(steam_id: "76561197960700001", persona_name: "Gone")
    seat_candidate(deleted, "archives")
    deleted.update_columns(deleted_at: Time.current, steam_id: nil)
    idle = create_player(steam_id: "76561197960700002", persona_name: "Idle")
    seat_candidate(idle, "archives")
    [ @member, @other, inactive, banned, bot, deleted ].each { complete_set(it, at: inside) }

    assert_equal [ @member.id ], race.fetch("archives").map(&:player_id)
    assert_equal Game::Services::KEYS, race.keys
    assert_empty race.fetch("strategy")
  end

  test "ranks by figure, then the earlier last counted event, then the lower player id" do
    third = create_player(steam_id: "76561197960700003", persona_name: "Third")
    [ @member, @other, third ].each { seat_candidate(it, "archives") }
    complete_set(@member, at: @to - 3.days)
    complete_set(@member, at: @to - 1.day)
    complete_set(@other, at: @to - 4.days)
    complete_set(@other, at: @to - 2.days)
    complete_set(third, at: @to - 4.days)
    complete_set(third, at: @to - 2.days)
    lone = create_player(steam_id: "76561197960700004", persona_name: "Lone")
    seat_candidate(lone, "archives")
    complete_set(lone, at: @to - 5.days)

    first_of_tie, second_of_tie = [ @other, third ].sort_by(&:id)

    assert_equal [ first_of_tie.id, second_of_tie.id, @member.id, lone.id ], race.fetch("archives").map(&:player_id)
    assert_equal [ 2, 2, 2, 1 ], race.fetch("archives").map(&:figure)
  end

  test "a service filter reads only that service's branch and equals its entry of the full race" do
    seat_candidate(@member, *Game::Services::KEYS)
    seat_candidate(@other, "exchanges")
    record_history
    full = race

    Game::Services::KEYS.each do |service|
      assert_equal full.slice(service), Game::SeatRace.call(from: @from, to: @to, service:), service
    end
    assert_equal [ "exchanges" ], Game::SeatRace.call(from: @from, to: @to, service: "exchanges").keys
  end

  test "the seat race and the service measures count the same figures from the same history" do
    seat_candidate(@member, *Game::Services::KEYS)
    record_history

    measured = Game::ServiceMeasures.call(now: @to).find { it.player_id == @member.id }.figures
    raced = Game::SeatRace.call(from: nil, to: @to + 1.second).transform_values { it.find { |standing| standing.player_id == @member.id }&.figure }

    assert_equal measured, raced
  end
end
