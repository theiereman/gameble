require "test_helper"
require_relative "../../../app/domains/game/test/support/service_grades"
require_relative "../../support/market"
require_relative "../../support/duels"
require_relative "../../../app/domains/game/test/support/game_trades"
require_relative "../../../app/domains/game/test/support/discoveries"
require_relative "../../../app/domains/game/test/support/set_tiers"
require_relative "../../../app/domains/accounts/test/support/player_records"
require_relative "../../../app/domains/market/test/support/market_wallets"
require_relative "../../../app/domains/game/test/support/achievement_records"

class Game::ServiceMeasuresTest < ActiveSupport::TestCase
  include ServiceGrades
  include MarketSettings
  include Duels
  include GameTrades
  include Discoveries
  include SetTiers
  include PlayerRecords
  include MarketWallets
  include AchievementRecords

  setup do
    @member = accounts_players(:player)
    @other = accounts_players(:moderator)
  end

  def measures = Game::ServiceMeasures.call(now: Time.current)

  def figures_of(player) = measures.find { it.player_id == player.id }

  def accept_trade(one, other, status: "accepted")
    proposer, recipient = [ one, other ].sort_by(&:id)
    create_trade_row!(proposer, recipient, status:, proposed_at: Time.current, expires_at: 1.day.from_now)
  end

  def finish_duel(player, practice: false, rules_version: 3)
    duel = active_duel
    duel.update!(state: "finished", result: "draw", ended_at: Time.current, mode: practice ? "practice" : "live")
    duel.update_columns(rules_version:, ending: ("points" if rules_version > 1))
    seat(duel, player)
  end

  def unlock(player, achievement, claimed: false)
    record_achievement!(player, achievement, claimed:)
  end

  def seat(duel, player)
    seat_challenger!(duel, player)
  end

  test "measures each service and the days of service of an active member" do
    claim_bonus_days(@member, 3)
    complete_sets(@member, 2)
    record_set_tier!(@member, 1, "gold")
    settings = open_market!
    { "sale" => 100, "purchase" => -40, "mint" => 7, "commission" => -5 }.each do |kind, delta|
      ledger_line!(@member, kind, available: delta, settings:)
    end
    accept_trade(@member, @other)
    accept_trade(accounts_players(:administrator), @member)
    reassign_discovery!(catalog_card_seasons(:portal_one).id, @member, at: Time.current)
    finish_duel(@member)
    finish_duel(@member, practice: true)
    finish_duel(@member, rules_version: 1)
    accept_trade(@member, @other, status: "open")
    seat(active_duel.tap(&:save!), @member)

    measure = figures_of(@member)

    assert_equal({ "archives" => 2, "bourse" => 147, "exchanges" => 2, "exploration" => 1, "strategy" => 1 }, measure.figures)
    assert_equal 3, measure.days_of_service
    assert_empty measure.feats
  end

  test "reads which services' top feats a member has unlocked, claimed or not, and nothing else" do
    claim_bonus_days(@member, 1)
    claim_bonus_days(@other, 1)
    unlock(@member, "prospecting_targets_exceeded")
    unlock(@member, "boosters_5000", claimed: true)
    unlock(@member, "boosters_1000")
    unlock(@other, "friends_25")

    assert_equal [ "archives", "exploration" ], figures_of(@member).feats
    assert_equal [ "exchanges" ], figures_of(@other).feats
  end

  test "only members not banned, not deleted, not bots and with a claim in the last 30 days are measured" do
    claim_bonus_days(@member, 1, last: 29.days.ago.utc.to_date)
    claim_bonus_days(@other, 1, last: 30.days.ago.utc.to_date)
    claim_bonus_days(accounts_players(:banned), 1)
    deleted = accounts_players(:administrator)
    claim_bonus_days(deleted, 1)
    deleted.update_columns(deleted_at: Time.current, steam_id: nil)
    bot = create_player(bot_of_id: @member.id, persona_name: "Bot", visibility: "private")
    claim_bonus_days(bot, 1)

    assert_equal [ @member.id ], measures.map(&:player_id)
    assert_equal({ "archives" => 0, "bourse" => 0, "exchanges" => 0, "exploration" => 0, "strategy" => 0 }, figures_of(@member).figures)
  end
end
