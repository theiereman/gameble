require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../support/shooting_duels"
require_relative "../../support/holdings"
require_relative "../../support/singleton_stub"
require_relative "../../../app/domains/game/test/support/sale_entries"
require_relative "../../../app/domains/game/test/support/pack_reads"
require_relative "../../../app/domains/game/test/support/removal_records"
require_relative "../../../app/domains/game/test/support/game_internals"
require_relative "../../../app/domains/market/test/support/market_account_reads"

# A ban, a deletion or a switch to private ends duels through steps that publish nothing: each subscriber of the
# duel events does its part once, on the outer event, from the rows those steps left.
class Game::RemovalAftermathTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include LiveDuels
  include ShootingDuels
  include Holdings
  include SingletonStub
  include SaleEntries
  include PackReads
  include RemovalRecords
  include GameInternals
  include MarketAccountReads

  setup do
    travel_to Time.zone.now.change(usec: 0)
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @staff = accounts_players(:administrator)
    shooting_deck(@lea, values: Array.new(8) { |index| [ index + 3, 2 ] })
    shooting_deck(@hugo)
    befriend(@lea, @hugo)
    @mine = catalog_card_seasons(:portal_one).id
    @theirs = catalog_card_seasons(:rare_card_one).id
    hold(@lea, @mine, 3)
    hold(@hugo, @theirs, 2)
  end

  def staked_duel
    trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { @theirs => 1 }, request: { @mine => 2 }).value!
    challenge = Game::ChallengeFromTrade.new.call(player: @lea, trade_id: trade.id, days: 1).value!
    Game::AcceptChallenge.new.call(player: @hugo, token: challenge.token, move_number: challenge.reload.move_number).value!
  end

  def open_challenge = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days: 2).value!

  def ban(player) = Accounts::BanPlayer.new.call(staff: @staff, player:, reason: "Insults in the name").value!

  def events(type) = Rails.configuration.event_store.read.of_type(type).count

  def jobs(type) = enqueued_jobs.select { it[:job] == type }

  def stream_notices = jobs(PlayerStreamJob).flat_map { it[:args].first }.map(&:symbolize_keys)

  def duel_notices = stream_notices.select { it[:topic] == "duels" }.map { it.slice(:player_id, :kind) }

  def pushed = jobs(PushNoticeJob).flat_map { it[:args].first }.map { it.symbolize_keys.slice(:player_id, :kind) }

  def counted
    seen = []
    stub_singleton(Sentry::Metrics, :count, ->(name, attributes: nil, **) { seen << name }) { yield }
    seen
  end

  def card_back_jobs = card_back_job_args.map { |args| [ args.first, args.last["retroactive"] ] }

  def achievement_jobs_for(player) = achievement_job_args.count([ player.id ])

  def assert_duel_finished_follow_ups(duel, winner, loser)
    assert_equal 0, events(Game::DuelFinished)
    assert_equal [ "removed", winner.id ], [ duel.reload.ending, duel.seats.find_by!(role: duel.result).player_id ]
    assert_includes duel_notices, { player_id: winner.id, kind: "finished" }
    assert_equal 1, jobs(DuelStreamJob).count { it[:args].first == duel.id }
    assert_includes pushed, { player_id: winner.id, kind: "duel_finished" }
    assert_equal 1, achievement_jobs_for(winner)
    assert_equal 1, achievement_jobs_for(loser)
    assert_includes wanted_refresh_player_ids, winner.id
  end

  test "banning a player in a staked duel tells every subscriber once, without the duel event" do
    duel = staked_duel
    clear_enqueued_jobs

    metrics = counted { ban(@lea) }

    assert_duel_finished_follow_ups(duel, @hugo, @lea)
    assert_equal [ "duel.finished" ], metrics.grep("duel.finished")
    assert_equal 0, events(Game::SeasonAllocationReceived)
    assert_includes card_back_jobs, [ @hugo.id, true ]
  end

  test "deleting a player in a staked duel tells every subscriber once, without the duel event" do
    duel = staked_duel
    clear_enqueued_jobs

    metrics = counted { Accounts::DeletePlayer.new.call(player: @lea).value! }

    assert_duel_finished_follow_ups(duel, @hugo, @lea)
    assert_equal [ "duel.finished" ], metrics.grep("duel.finished")
    assert_equal [ nil, @hugo.id ], duel.seats.order(:role).pluck(:player_id)
  end

  test "banning a player who sent a challenge tells the opponent it lapsed, without the lapse event" do
    duel = open_challenge
    clear_enqueued_jobs

    ban(@lea)

    assert_equal 0, events(Game::DuelChallengeLapsed)
    assert_equal "lapsed", duel.reload.state
    assert_equal [ { player_id: @hugo.id, kind: "lapsed" } ], duel_notices.select { it[:player_id] == @hugo.id }
    assert_includes pushed, { player_id: @lea.id, kind: "duel_lapsed" }
    assert_empty jobs(DuelStreamJob)
  end

  test "deleting a player who sent a challenge tells the opponent it lapsed once" do
    duel = open_challenge
    clear_enqueued_jobs

    Accounts::DeletePlayer.new.call(player: @lea).value!

    assert_equal 0, events(Game::DuelChallengeLapsed)
    assert_equal "lapsed", duel.reload.state
    assert_equal [ { player_id: @hugo.id, kind: "lapsed" } ], duel_notices.select { it[:player_id] == @hugo.id }
  end

  test "a player turning private tells the opponent of a challenge and of a trade duel that ended" do
    challenge = open_challenge
    clear_enqueued_jobs

    Accounts::SetVisibility.new.call(player: @lea, visibility: "private").value!

    assert_equal 0, events(Game::DuelChallengeLapsed)
    assert_equal "lapsed", challenge.reload.state
    assert_equal [ { player_id: @hugo.id, kind: "lapsed" } ], duel_notices.select { it[:player_id] == @hugo.id }
    assert_includes pushed, { player_id: @lea.id, kind: "duel_lapsed" }
  end

  test "a trade duel challenge lapsed by a player turning private tells the opponent and the trades once" do
    trade = Game::ProposeTrade.new.call(player: @hugo, recipient: @lea, offer: { @theirs => 1 }, request: { @mine => 2 }).value!
    duel = Game::ChallengeFromTrade.new.call(player: @lea, trade_id: trade.id, days: 1).value!
    clear_enqueued_jobs

    Accounts::SetVisibility.new.call(player: @lea, visibility: "private").value!

    assert_equal 0, events(Game::DuelChallengeLapsed)
    assert_equal "lapsed", duel.reload.state
    assert_equal [ { player_id: @hugo.id, kind: "lapsed" } ], duel_notices.select { it[:player_id] == @hugo.id }
    assert_includes stream_notices.map { it.slice(:player_id, :topic) }, { player_id: @hugo.id, topic: "trades" }
  end

  test "a player turning friends only ends nothing" do
    open_challenge
    clear_enqueued_jobs

    Accounts::SetVisibility.new.call(player: @lea, visibility: "friends_only").value!

    assert_empty duel_notices
    assert_empty pushed
  end

  test "a duel that ended before the removal is not told again" do
    duel = open_challenge
    Game::CancelChallenge.new.call(player: @lea, token: duel.token, move_number: duel.reload.move_number)
    clear_enqueued_jobs
    travel 1.minute

    ban(@lea)

    assert_empty duel_notices
    assert_empty pushed
  end

  test "a sign-up fills the bank and builds the game decks without publishing, and is counted once" do
    steam_id = "76561197960287777"
    add_a_card_of_each_other_tier(Catalog::PublishedSeason.call)

    metrics = counted { Accounts::SignIn.new.call(steam_id:).value! }

    player = Accounts::PlayerDirectory.call.find_by!(steam_id:)
    assert_equal 10, pack_count(player_id: player.id)
    assert_equal 0, events(Game::BankFilled)
    assert_equal 0, events(Game::GameDecksCreated)
    assert_equal [ "player.registered" ], metrics.grep("player.registered")
  end

  test "the set a duel's pot completed for the winner reaches the feed, the live strip, the card backs and the achievements" do
    staked_duel
    since = Time.current
    Game::LoseByRemoval::Silent.new.call(player: @lea).value!
    valve = catalog_sets(:valve_one)
    reach_set_tier(@hugo, valve.id, "complete", reached_at: since)
    clear_enqueued_jobs
    banned = Accounts::PlayerBanned.new(data: { player_id: @lea.id, staff_id: @staff.id }, metadata: { timestamp: since })

    handle_removal_follow_ups(banned)
    RemovalNotices.call(banned)

    assert_equal 1, feed_entry_count(player_id: @hugo.id, kind: "set")
    assert_equal 1, jobs(LiveFeedJob).size
    assert_includes card_back_jobs, [ @hugo.id, false ]
    assert_equal 1, achievement_jobs_for(@hugo)
  end
end
