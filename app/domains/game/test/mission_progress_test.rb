require "test_helper"
require "support/game_packs"
require "support/live_duels"
require "support/catalog_seeds"
require_relative "../../catalog/test/support/card_seasons"
require_relative "../../catalog/test/support/catalog_cards"
require_relative "../../catalog/test/support/pixel_step_records"
require_relative "../../catalog/test/support/season_records"
require_relative "support/mission_records"
require_relative "support/duel_endings"

# What counts for a mission read from what the game itself stores, and the one record a finished mission leaves.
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
  include DuelEndings

  setup do
    @player = accounts_players(:player)
    @day = mission_day("capsules", days: 2)
  end

  def afternoon = @day.in_time_zone("UTC") + 15.hours
  def last_second = midnight - 1.second
  def midnight = @day.next_day.in_time_zone("UTC")

  def open_one
    create_pack(@player)
    Game::OpenPack.new.call(player: @player).value!
  end

  def recorded_events(player = @player) = game_events(player, Game::MissionCompleted)

  test "only standard capsules count: nineteen of them and one of every special kind make 19" do
    travel_to(afternoon) do
      open_capsules!(@player, 19, on: @day)
      Game::Pack.kinds.keys.without("regular").each { create_pack(@player, kind: it, opened_at: Time.current) }

      assert_equal "19 / 20", mission_progress(@player, "capsules")
    end
  end

  test "opening the twentieth standard capsule finishes the mission and records it once, at the opening's own time" do
    travel_to(afternoon) do
      open_capsules!(@player, 19, on: @day)
      pack = nil
      record_missions { pack = open_one }

      assert_equal "20 / 20", mission_progress(@player, "capsules")
      completion = mission_completions(@player).sole
      assert_equal [ "capsules", @day, pack.opened_at, nil ],
        [ completion.mission, completion.period_start, completion.completed_at, completion.pack_id ]
      assert_equal [ { player_id: @player.id, mission: "capsules", period_start: @day.iso8601 } ], recorded_events.map(&:data)

      record_missions { open_one }

      assert_equal "20 / 20", mission_progress(@player, "capsules")
      assert_equal completion, mission_completions(@player).sole
      assert_equal 1, recorded_events.size
    end
  end

  test "a capsule opened in the day's last second counts on that day and not on the next" do
    create_pack(@player, opened_at: last_second, available_at: last_second - 1.minute)

    assert_equal "1 / 20", mission_progress(@player, "capsules", now: last_second)
    assert_equal "0 / 20", mission_progress(@player, "capsules", now: midnight)
  end

  test "a record written after midnight goes on the day of the action" do
    travel_to(last_second) do
      open_capsules!(@player, 19, on: @day)
      open_one
      assert_equal 1, mission_completion_jobs.size
    end

    travel_to(midnight + 5.minutes) do
      record_missions

      completion = mission_completions(@player).sole
      assert_equal [ @day, last_second ], [ completion.period_start, completion.completed_at ]
      assert_equal "0 / 20", mission_progress(@player, "capsules")
    end
  end

  test "an unfinished day ends in silence: the next one starts at zero, with no record and no event" do
    travel_to(afternoon) { open_capsules!(@player, 12, on: @day) }
    assert_equal "12 / 20", mission_progress(@player, "capsules", now: last_second)

    travel_to(midnight) do
      assert_equal "0 / 20", mission_progress(@player, "capsules")
      assert_equal 0, mission_completion_count(@player)
      assert_empty recorded_events
    end
  end

  test "the Daily Pixel mission is finished by a game that ended, found or not" do
    @day = mission_day("daily_pixel")
    travel_to(afternoon) do
      game_in_season!(season_id: catalog_seasons(:one).id, slug: "extra-game", title: "Extra Game", french_title: "Jeu en plus")
      puzzle = Game::DailyPixel::Draw.new.call(date: @day).value!
      store_pixel_steps!(puzzle.card_season_id)
      right = Catalog::CardViews.call([ puzzle.card_season_id ], locale: "en").fetch(puzzle.card_season_id).id
      wrong = Catalog::CardViews.call(card_season_ids(catalog_seasons(:one).id), locale: "en").values.map(&:id) - [ right ]

      { player: [ [ right ], "1 / 1" ], moderator: [ wrong.first(5), "1 / 1" ], administrator: [ wrong.first(1), "0 / 1" ] }.each do |name, (slugs, expected)|
        player = accounts_players(name)
        record_missions do
          slugs.each { |slug| Game::DailyPixel::Answer.new.call(player:, puzzle_token: puzzle.token, slug:, season_number: 1, now: afternoon).value! }
        end

        assert_equal expected, mission_progress(player, "daily_pixel"), slugs.inspect
        assert_equal expected == "1 / 1" ? [ "daily_pixel" ] : [], mission_completions(player).map(&:mission), slugs.inspect
      end
    end
  end

  {
    "won on points" => [ ->(test, duel) { test.end_on_points(duel, winner: :challenger) }, "1 / 1" ],
    "lost on points" => [ ->(test, duel) { test.end_on_points(duel, winner: :opponent) }, "1 / 1" ],
    "drawn on points" => [ ->(test, duel) { test.end_on_points(duel, winner: :draw) }, "1 / 1" ],
    "left" => [ ->(test, duel) { test.leave_practice(duel) }, "0 / 1" ],
    "replaced by a new one" => [ ->(test, _duel) { test.replace_practice }, "0 / 1" ]
  }.each do |outcome, (finishing, expected)|
    test "a practice duel #{outcome} leaves its mission at #{expected}" do
      @day = mission_day("practice_duel")
      deck_of(@player)
      travel_to(afternoon) do
        duel = start_practice(@player)
        record_missions { finishing.call(self, duel) }

        assert_equal expected, mission_progress(@player, "practice_duel")
        assert_equal expected == "1 / 1" ? [ "practice_duel" ] : [], mission_completions(@player).map(&:mission)
      end
    end
  end

  def leave_practice(duel) = Game::EndPracticeDuel.new.call(player: @player, token: duel.token).value!
  def replace_practice = start_practice(@player)

  test "recording a mission refuses one that does not run that day, and writes nothing under its target" do
    travel_to(afternoon) do
      open_capsules!(@player, 19, on: @day)

      assert_equal :mission_not_running, Game::Missions::Complete.new.call(player: @player, mission: "nothing", period_start: @day, completed_at: Time.current).failure
      assert_equal false, Game::Missions::Complete.new.call(player: @player, mission: "capsules", period_start: @day, completed_at: Time.current).value!
      assert_equal 0, mission_completion_count(@player)
    end
  end
end
