require "test_helper"
require_relative "../../app/domains/game/test/support/squad_fixtures"
require_relative "../../app/domains/market/test/support/market_signals"

class StaffQueueTest < ActiveSupport::TestCase
  include SquadFixtures
  include MarketSignals

  setup do
    @world = build_squad_world
    @squad = @world.public_squad
    @leader = leader_of(@squad)
    @other = accounts_players(:player)
  end

  def leader_of(squad) = Accounts::PlayerById.call(squad.leader_id)

  def report(reported, kind: "profile", token: nil, text: nil, reason: "other", at: Time.current)
    travel_to(at) do
      Accounts::ReportPlayer.new.call(reporter: create_player(steam_id: next_squad_steam_id), reported:, reason:, subject_kind: kind, subject_token: token, subject_text: text).value!
    end
  end

  test "a flagged name, a profile report and a message report make three items, and confirming the name leaves two" do
    @squad.update_columns(name_review: "flagged", name_review_at: 3.hours.ago)
    report(@other, reason: "cheating", at: 2.hours.ago)
    report(@other, kind: "trade_message", token: "m" * 24, text: "Insult", at: 1.hour.ago)

    queue = StaffQueue.call

    assert_equal 3, queue.count
    assert_equal %i[squad_flagged profile_reported message_reported], queue.items.map(&:kind)
    assert_equal [ @squad.token, @other.token, "m" * 24 ], queue.items.map(&:token)

    Game::Squads::ConfirmNameFlag.new.call(staff: accounts_players(:moderator), squad_token: @squad.token, name_key: @squad.name_key).value!

    assert_equal %i[profile_reported message_reported], StaffQueue.call.items.map(&:kind)
    assert_equal 2, StaffQueue.count
  end

  test "a squad flagged and reported is one item, the oldest of the two dates, and a reported clear name is an item with its key" do
    @squad.update_columns(name_review: "flagged", name_review_at: 1.hour.ago)
    report(@leader, kind: "squad_name", token: @squad.token, text: @squad.name, reason: "inappropriate_name", at: 5.hours.ago)
    full = @world.full_squad
    report(leader_of(full), kind: "squad_name", token: full.token, text: full.name, reason: "inappropriate_name", at: 2.hours.ago)

    items = StaffQueue.call.items

    assert_equal [ @squad.token, full.token ], items.map(&:token)
    assert_equal %i[squad_flagged squad_reported], items.map(&:kind)
    assert_in_delta 5.hours.ago, items.first.at, 5
    assert_equal [ @squad.name_key, full.name_key ], items.map(&:name_key)
  end

  test "an unchecked name is an item, a pending or dissolved squad's name is not, and a reported pending name only opens its page" do
    @squad.update_columns(name_review: "unchecked", name_review_at: 1.hour.ago)
    @world.full_squad.update_columns(name_review: "pending")
    @world.dissolved_squad.update_columns(name_review: "flagged", name_review_at: 1.hour.ago)
    report(leader_of(@world.full_squad), kind: "squad_name", token: @world.full_squad.token, text: "Garde Pleine", reason: "inappropriate_name", at: 30.minutes.ago)

    items = StaffQueue.call.items

    assert_equal [ :squad_unchecked, :squad_reported ], items.map(&:kind)
    assert_equal [ @squad.token, @world.full_squad.token ], items.map(&:token)
    assert_equal [ true, false ], items.map(&:squad_name?)
  end

  test "a name with no review date takes the squad's creation date instead of sorting first" do
    @squad.update_columns(name_review: "flagged", name_review_at: nil, created_at: 10.hours.ago)
    report(@other, reason: "cheating", at: 1.hour.ago)
    @world.full_squad.update_columns(name_review: "unchecked", name_review_at: 5.hours.ago)

    items = StaffQueue.call.items

    assert_equal [ @squad.token, @world.full_squad.token, @other.token ], items.map(&:token)
    assert items.all?(&:at)
  end

  test "a tied pair is one item until staff decide it" do
    forget_tied_accounts!
    low, high = [ @other, accounts_players(:administrator) ].sort_by(&:id)
    %w[one_way_trades minimum_price_sales].each { tie_accounts!(low, high, it, refreshed_at: 1.hour.ago) }
    @squad.update_columns(name_review: "clear")

    item = StaffQueue.call.items.sole

    assert_equal [ :accounts_tied, "#{low.token}-#{high.token}" ], [ item.kind, item.token ]
  end

  test "a profile reported for its name reads as a username" do
    report(@other, reason: "inappropriate_name")

    assert_equal [ :username_reported ], StaffQueue.call.items.map(&:kind)
  end
end
