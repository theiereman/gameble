require "test_helper"
require "support/catalog_seeds"
require "support/game_packs"
require_relative "../support/squad_wars"

class Game::Squads::GrantWarCapsuleTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include CatalogSeeds
  include GamePacks
  include SquadWars

  setup do
    build_war
    @war.update!(status: "settled", winner_side_id: @our_side.id, decided_by: "fronts", settled_at: @monday + 8.days)
    @winner = @ours.first
  end

  def grant(player = @winner) = Game::Squads::GrantWarCapsule.new.call(player:, war: @war.reload)
  def capsules(player = @winner) = Game::Pack.where(player_id: player.id, kind: "war")
  def tiers_of(pack) = Catalog::CardSeasonTiers.call(pack.card_season_ids).then { |by_id| pack.card_season_ids.map { by_id.fetch(it) } }
  def roster_row(player) = Game::SquadWarMember.find_by!(player_id: player.id, starts_at: @monday)

  test "a winner on the roster gets one war capsule of three cards with one Epic or better, linked to the roster row" do
    pack = grant.value!

    assert_equal [ pack ], capsules.to_a
    assert_equal Game::Pack::WAR_SIZE, pack.card_season_ids.size
    assert pack.card_season_ids.any? { Catalog::CardSeasonTiers.call([ it ]).fetch(it) >= Game::RewardDraw::MIN_TIER }
    assert_equal pack.id, roster_row(@winner).capsule_pack_id
    assert_equal 1, Rails.configuration.event_store.read.of_type(Game::WarCapsuleGranted).count
  end

  test "a rerun grants nothing twice" do
    grant.value!

    assert_no_difference -> { Game::Pack.count } do
      assert grant.success?
    end
    assert_equal 1, Rails.configuration.event_store.read.of_type(Game::WarCapsuleGranted).count
  end

  test "a member who left gets none" do
    roster_row(@winner).update!(left_at: @monday + 2.days)

    assert_no_difference -> { Game::Pack.count } do
      assert grant.success?
    end
  end

  test "a banned player and a deleted player get none" do
    banned, deleted = @ours
    banned.update!(banned_at: Time.current)
    deleted.update!(deleted_at: Time.current, steam_id: nil)

    assert_no_difference -> { Game::Pack.count } do
      assert grant(banned).success?
      assert grant(deleted).success?
    end
  end

  test "a member of the losing side gets none" do
    assert_no_difference -> { Game::Pack.count } do
      assert grant(@theirs.first).success?
    end
  end

  test "without a published season nothing is granted and the roster row stays free" do
    without_published_season do
      assert grant.failure?
    end

    assert_nil roster_row(@winner).capsule_pack_id
    assert_empty capsules
  end

  test "an unopened war capsule is redrawn in the published season, each card in its old tier" do
    pack = grant.value!
    tiers = tiers_of(pack)
    season = seed_card_seasons(distinct_scores(150))

    perform_enqueued_jobs { Catalog::PublishSeason.new.call(number: season.number, name_en: "Spring", name_fr: "Printemps").value! }

    pack.reload
    assert_equal season.id, pack.season_id
    assert_equal tiers, tiers_of(pack)
  end

  test "the handler of a settled war enqueues one grant per winner still on the roster" do
    roster_row(@ours.last).update!(left_at: @monday + 2.days)

    assert_enqueued_jobs 1, only: Game::Squads::GrantWarCapsuleJob do
      Game::Handlers::WarCapsules.call(Game::SquadWarSettled.new(data: { war_token: @war.token }))
    end
    assert_enqueued_with(job: Game::Squads::GrantWarCapsuleJob, args: [ @war.token, @winner.id ])
  end

  test "the job grants through the operation and a second run adds nothing" do
    2.times { Game::Squads::GrantWarCapsuleJob.perform_now(@war.token, @winner.id) }

    assert_equal 1, capsules.count
  end

  test "settling a war grants the winners' capsules through the event" do
    @war.update!(status: "running", winner_side_id: nil, decided_by: nil, settled_at: nil)

    perform_enqueued_jobs only: Game::Squads::GrantWarCapsuleJob do
      Game::Squads::SettleWar.new.call(war: @war, now: @monday + 7.days + Game::Squads::SETTLEMENT_GRACE).value!
    end

    winner_id = @war.reload.winner_side_id
    assert_equal 2, Game::Pack.where(kind: "war").count
    assert_equal 2, Game::SquadWarMember.where(side_id: winner_id).where.not(capsule_pack_id: nil).count
  end

  test "an export of a roster member lists the war, the outcome, the departure and the capsule" do
    pack = grant.value!
    roster_row(@ours.last).update!(left_at: @monday + 2.days)

    kept = Game::ExportOf.call(@winner).squad_wars.sole
    left = Game::ExportOf.call(@ours.last).squad_wars.sole
    lost = Game::ExportOf.call(@theirs.first).squad_wars.sole

    assert_equal [ @monday, "won", pack.token, nil ], [ kept.starts_at, kept.outcome, kept.capsule_token, kept.left_at ]
    assert_equal [ "won", nil ], [ left.outcome, left.capsule_token ]
    assert_not_nil left.left_at
    assert_equal [ "lost", nil ], [ lost.outcome, lost.capsule_token ]
    assert_includes Game::ExportOf.call(@winner).packs.map(&:token), pack.token
  end

  test "releasing a player drops the capsule and leaves the roster row" do
    grant.value!

    Game::ReleasePlayer.new.call(player: @winner).value!

    assert_empty capsules
    assert_nil roster_row(@winner).capsule_pack_id
  end

  test "the job retries a refused grant, and the hourly job re-enqueues the capsules a settled war still owes" do
    assert_raises(Game::Squads::GrantWarCapsuleJob::Refused) do
      without_published_season { Game::Squads::GrantWarCapsuleJob.new.perform(@war.token, @winner.id) }
    end
    @war.update!(settled_at: @monday + 8.days)
    roster_row(@ours.last).update!(capsule_pack_id: grant(@ours.last).value!.id)

    assert_enqueued_jobs 1, only: Game::Squads::GrantWarCapsuleJob do
      Game::Squads::WeeklyWarsJob.perform_now(now: @monday + 9.days)
    end
    assert_enqueued_with(job: Game::Squads::GrantWarCapsuleJob, args: [ @war.token, @winner.id ])
  end

  test "a capsule still owed two weeks after the war was settled is given up" do
    @war.update!(settled_at: @monday + 8.days)

    assert_no_enqueued_jobs only: Game::Squads::GrantWarCapsuleJob do
      Game::Squads::WeeklyWarsJob.perform_now(now: @monday + 22.days + 1.hour)
    end
  end
end
