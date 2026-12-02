require "test_helper"
require_relative "../../support/service_grades"
require_relative "../../support/market"
require_relative "../../support/duels"

class Game::ServiceMeasuresTest < ActiveSupport::TestCase
  include ServiceGrades
  include MarketSettings
  include Duels

  setup do
    @member = accounts_players(:player)
    @other = accounts_players(:moderator)
  end

  def measures = Game::ServiceMeasures.call(now: Time.current)

  def figures_of(player) = measures.find { it.player_id == player.id }

  def accept_trade(one, other, status: "accepted")
    low, high = [ one, other ].sort_by(&:id)
    Game::Trade.insert_all!([ { low_player_id: low.id, high_player_id: high.id, proposer_id: low.id, recipient_id: high.id, status:,
      proposed_at: Time.current, expires_at: 1.day.from_now, token: SecureRandom.base58(24) } ])
  end

  def finish_duel(player, practice: false)
    duel = active_duel
    duel.update!(state: "finished", result: "draw", ended_at: Time.current, practice:)
    seat(duel, player)
  end

  def unlock(player, achievement, claimed_at: nil)
    Game::AchievementUnlock.create!(player_id: player.id, achievement:, unlocked_at: Time.current, claimed_at:)
  end

  def seat(duel, player)
    Game::DuelSeat.create!(duel_id: duel.id, role: "challenger", player_id: player.id, status: "left")
  end

  test "measures each service and the days of service of an active member" do
    claim_days(@member, 3)
    complete_sets(@member, 2)
    Game::SetTier.insert_all!([ { player_id: @member.id, set_id: 1, tier: "gold", reached_by: "trade", reached_at: Time.current } ])
    settings = open_market!
    { "sale" => 100, "purchase" => -40, "mint" => 7, "commission" => -5 }.each do |kind, delta|
      Game::Market::LedgerEntry.create!(player_id: @member.id, kind:, available_delta: delta, settings_id: settings.id)
    end
    accept_trade(@member, @other)
    accept_trade(accounts_players(:administrator), @member)
    Game::FirstDiscovery.where(card_season_id: catalog_card_seasons(:portal_one).id).update_all(player_id: @member.id)
    finish_duel(@member)
    finish_duel(@member, practice: true)
    accept_trade(@member, @other, status: "open")
    seat(active_duel.tap(&:save!), @member)

    measure = figures_of(@member)

    assert_equal({ "archives" => 2, "bourse" => 147, "exchanges" => 2, "exploration" => 1, "strategy" => 1 }, measure.figures)
    assert_equal 3, measure.days_of_service
    assert_empty measure.feats
  end

  test "reads which services' top feats a member has unlocked, claimed or not, and nothing else" do
    claim_days(@member, 1)
    claim_days(@other, 1)
    unlock(@member, "prospecting_targets_exceeded")
    unlock(@member, "boosters_5000", claimed_at: Time.current)
    unlock(@member, "boosters_1000")
    unlock(@other, "friends_25")

    assert_equal [ "archives", "exploration" ], figures_of(@member).feats
    assert_equal [ "exchanges" ], figures_of(@other).feats
  end

  test "only members not banned, not deleted, not bots and with a claim in the last 30 days are measured" do
    claim_days(@member, 1, last: 29.days.ago.utc.to_date)
    claim_days(@other, 1, last: 30.days.ago.utc.to_date)
    claim_days(accounts_players(:banned), 1)
    deleted = accounts_players(:administrator)
    claim_days(deleted, 1)
    deleted.update_columns(deleted_at: Time.current, steam_id: nil)
    bot = Accounts::Player.create!(bot_of_id: @member.id, persona_name: "Bot", visibility: "private")
    claim_days(bot, 1)

    assert_equal [ @member.id ], measures.map(&:player_id)
    assert_equal({ "archives" => 0, "bourse" => 0, "exchanges" => 0, "exploration" => 0, "strategy" => 0 }, figures_of(@member).figures)
  end
end
