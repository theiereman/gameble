require "test_helper"
require "support/game_packs"
require "support/live_duels"
require "support/catalog_seeds"
require_relative "../../catalog/test/support/card_seasons"
require_relative "../../catalog/test/support/catalog_cards"
require_relative "../../catalog/test/support/pixel_step_records"
require_relative "../../catalog/test/support/season_records"
require_relative "support/mission_records"
require_relative "support/practice_endings"

# The day's three missions: what counts for each, read live, and the one record a finished mission leaves.
class Game::MissionProgressTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include GamePacks
  include LiveDuels
  include CatalogSeeds
  include CardSeasons
  include CatalogCards
  include SeasonRecords
  include PixelStepRecords
  include MissionRecords
  include PracticeEndings

  DAY = Date.new(2026, 12, 25)
  NOW = Time.utc(2026, 12, 25, 15)
  LAST_SECOND = Time.utc(2026, 12, 25, 23, 59, 59)
  NEXT_DAY = Time.utc(2026, 12, 26, 0, 0, 1)

  setup { @player = accounts_players(:player) }

  def progress(mission, player: @player, now: Time.current)
    panel = Game::Missions::Panel.call(player, bank: Game::BankSummary.call(player, now:), now:)
    line = panel.lines.find { it.key == mission }
    "#{line.count} / #{line.target}"
  end

  def recording(&) = perform_enqueued_jobs(only: Game::Missions::CompleteJob, &)

  def open_one
    create_pack(@player)
    Game::OpenPack.new.call(player: @player).value!
  end

  def recorded_events(player = @player) = game_events(player, Game::MissionCompleted)

  test "only standard capsules count: nineteen of them and one of every special kind make 19" do
    travel_to(NOW) do
      open_capsules!(@player, 19, on: DAY)
      Game::Pack.kinds.keys.without("regular").each { create_pack(@player, kind: it, opened_at: Time.current) }

      assert_equal "19 / 20", progress("capsules")
    end
  end

  test "opening the twentieth standard capsule finishes the mission and records it once, at the opening's own time" do
    travel_to(NOW) do
      open_capsules!(@player, 19, on: DAY)
      pack = nil
      recording { pack = open_one }

      assert_equal "20 / 20", progress("capsules")
      completion = mission_completions(@player).sole
      assert_equal [ "capsules", DAY, pack.opened_at, nil ],
        [ completion.mission, completion.period_start, completion.completed_at, completion.pack_id ]
      assert_equal [ { player_id: @player.id, mission: "capsules", period_start: "2026-12-25" } ], recorded_events.map(&:data)

      recording { open_one }

      assert_equal "20 / 20", progress("capsules")
      assert_equal completion, mission_completions(@player).sole
      assert_equal 1, recorded_events.size
    end
  end

  test "a capsule opened in the day's last second counts on that day and not on the next" do
    create_pack(@player, opened_at: LAST_SECOND, available_at: LAST_SECOND - 1.minute)

    assert_equal "1 / 20", progress("capsules", now: LAST_SECOND)
    assert_equal "0 / 20", progress("capsules", now: NEXT_DAY)
  end

  test "a record written after midnight goes on the day of the action" do
    travel_to(LAST_SECOND) do
      open_capsules!(@player, 19, on: DAY)
      open_one
      assert_equal 1, mission_completion_jobs.size
    end

    travel_to(NEXT_DAY + 5.minutes) do
      perform_enqueued_jobs(only: Game::Missions::CompleteJob)

      completion = mission_completions(@player).sole
      assert_equal [ DAY, LAST_SECOND ], [ completion.period_start, completion.completed_at ]
      assert_equal "0 / 20", progress("capsules")
    end
  end

  test "an unfinished day ends in silence: the next one starts at zero, with no record and no event" do
    travel_to(NOW) { open_capsules!(@player, 12, on: DAY) }
    assert_equal "12 / 20", progress("capsules", now: LAST_SECOND)

    travel_to(Time.utc(2026, 12, 26)) do
      assert_equal "0 / 20", progress("capsules")
      assert_equal 0, mission_completion_count(@player)
      assert_empty recorded_events
    end
  end

  test "the Daily Pixel mission is finished by a game that ended, found or not" do
    travel_to(NOW) do
      game_in_season!(season_id: catalog_seasons(:one).id, slug: "extra-game", title: "Extra Game", french_title: "Jeu en plus")
      puzzle = Game::DailyPixel::Draw.new.call(date: DAY).value!
      store_pixel_steps!(puzzle.card_season_id)
      right = Catalog::CardViews.call([ puzzle.card_season_id ], locale: "en").fetch(puzzle.card_season_id).id
      wrong = Catalog::CardViews.call(card_season_ids(catalog_seasons(:one).id), locale: "en").values.map(&:id) - [ right ]

      { player: [ [ right ], "1 / 1" ], moderator: [ wrong.first(5), "1 / 1" ], administrator: [ wrong.first(1), "0 / 1" ] }.each do |name, (slugs, expected)|
        player = accounts_players(name)
        recording do
          slugs.each { |slug| Game::DailyPixel::Answer.new.call(player:, puzzle_token: puzzle.token, slug:, season_number: 1, now: NOW).value! }
        end

        assert_equal expected, progress("daily_pixel", player:), slugs.inspect
        assert_equal expected == "1 / 1" ? [ "daily_pixel" ] : [], mission_completions(player).map(&:mission), slugs.inspect
      end
    end
  end

  {
    "won on points" => [ ->(test, duel) { test.end_practice_on_points(duel, winner: :challenger) }, "1 / 1" ],
    "lost on points" => [ ->(test, duel) { test.end_practice_on_points(duel, winner: :opponent) }, "1 / 1" ],
    "drawn on points" => [ ->(test, duel) { test.end_practice_on_points(duel, winner: :draw) }, "1 / 1" ],
    "left" => [ ->(test, duel) { test.leave_practice(duel) }, "0 / 1" ],
    "replaced by a new one" => [ ->(test, _duel) { test.replace_practice }, "0 / 1" ]
  }.each do |outcome, (finishing, expected)|
    test "a practice duel #{outcome} leaves its mission at #{expected}" do
      deck_of(@player)
      travel_to(NOW) do
        duel = start_practice(@player)
        recording { finishing.call(self, duel) }

        assert_equal expected, progress("practice_duel")
        assert_equal expected == "1 / 1" ? [ "practice_duel" ] : [], mission_completions(@player).map(&:mission)
      end
    end
  end

  def leave_practice(duel) = Game::EndPracticeDuel.new.call(player: @player, token: duel.token).value!
  def replace_practice = start_practice(@player)

  test "recording a mission refuses one that does not run that day, and writes nothing under its target" do
    travel_to(NOW) do
      open_capsules!(@player, 19, on: DAY)

      assert_equal :mission_not_running, Game::Missions::Complete.new.call(player: @player, mission: "nothing", period_start: DAY, completed_at: Time.current).failure
      assert_equal false, Game::Missions::Complete.new.call(player: @player, mission: "capsules", period_start: DAY, completed_at: Time.current).value!
      assert_equal 0, mission_completion_count(@player)
    end
  end

  test "every day has a list of known missions from the first list on, and none before" do
    calendar = Game::Missions::Calendar

    assert_equal %w[capsules daily_pixel practice_duel], calendar.daily(DAY).map(&:key)
    assert_empty calendar.daily(calendar::DAILY_LISTS.keys.min - 1)
    calendar::DAILY_LISTS.each_value { |keys| assert_equal keys, keys.map { Game::Missions::Catalogue.fetch(it).key } }
  end
end
