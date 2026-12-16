require "test_helper"
require "support/catalog_seeds"
require_relative "../../catalog/test/support/card_seasons"
require_relative "../../catalog/test/support/catalog_cards"
require_relative "../../catalog/test/support/pixel_step_records"
require_relative "../../catalog/test/support/season_records"
require_relative "support/daily_pixel_records"

class Game::DailyPixelAnswerTest < ActiveSupport::TestCase
  include CatalogSeeds
  include CardSeasons
  include CatalogCards
  include SeasonRecords
  include PixelStepRecords
  include DailyPixelRecords

  NOW = Time.utc(2026, 12, 15, 9, 0)

  setup do
    @player = accounts_players(:player)
    @season_id = catalog_seasons(:one).id
    game_in_season!(season_id: @season_id, slug: "extra-game", title: "Extra Game", french_title: "Jeu en plus")
    @puzzle = Game::DailyPixel::Draw.new.call(date: NOW.to_date).value!
    store_pixel_steps!(@puzzle.card_season_id)
    @answer_card = Catalog::CardViews.call([ @puzzle.card_season_id ], locale: "en").fetch(@puzzle.card_season_id)
  end

  def answer(slug, season_number: 1, player: @player, token: @puzzle.token, now: NOW)
    Game::DailyPixel::Answer.new.call(player:, puzzle_token: token, slug:, season_number:, now:)
  end

  def right = answer(@answer_card.id)
  def wrong_slugs = Catalog::CardViews.call(card_season_ids(@season_id), locale: "en").values.map(&:id) - [ @answer_card.id ]
  def game(player = @player, locale: "en") = Game::DailyPixel::Progress.call(player:, puzzle_token: @puzzle.token, locale:)
  def plays = Game::PixelPlay.where(player_id: @player.id)
  def answered_events = Rails.configuration.event_store.read.of_type(Game::DailyPixelAnswered).count

  test "the right game ends the play, sets found_at and reveals the game" do
    result = right

    assert result.success?
    play = plays.sole
    assert_equal [ NOW, NOW ], [ play.found_at, play.finished_at ]
    assert_equal 1, answered_events
    progress = game
    assert_equal :found, progress.state
    assert_equal [ [ @answer_card.title, true ] ], progress.attempts.map { [ it.title, it.hit ] }
    assert_equal [ @answer_card.title, @answer_card.publisher, @answer_card.year, @answer_card.rarity, @answer_card.image_url ], progress.reveal.deconstruct
  end

  test "a player who found the game and holds its capsule can be released" do
    assert right.success?
    assert collect.success?

    assert Game::ReleasePlayer.new.call(player: @player).success?
    assert_equal 0, plays.count
    assert_equal 0, Game::Pack.where(player_id: @player.id).count
  end

  test "a miss is kept as an attempt and the game goes on, hiding the game" do
    assert answer(wrong_slugs.first).success?

    progress = game
    assert_equal :playing, progress.state
    assert_equal [ false ], progress.attempts.map(&:hit)
    assert_nil progress.reveal
    assert_nil plays.sole.finished_at
    assert_equal 4, progress.left
  end

  test "the fifth miss ends the play without found_at and reveals the game" do
    wrong_slugs.first(5).each { assert answer(it).success? }

    progress = game
    assert_equal :failed, progress.state
    assert_equal 5, progress.attempts.size
    assert_nil plays.sole.found_at
    assert_not_nil plays.sole.finished_at
    assert_equal @answer_card.title, progress.reveal.title
  end

  test "once the play has ended no further answer is accepted" do
    wrong_slugs.first(5).each { answer(it) }

    assert_equal :finished, right.failure
    assert_equal 5, plays.sole.card_season_ids.size
  end

  test "an answer after the right game is refused" do
    right

    assert_equal :finished, answer(wrong_slugs.first).failure
  end

  test "a game already tried is refused, even through another season's edition" do
    tried = wrong_slugs.first
    answer(tried)
    published = published_season!(number: 2)
    insert_edition!(Catalog::PublishedCardSeasonId.call(slug: tried, season_number: 1), season_id: published.id)

    assert_equal :repeat, answer(tried).failure
    assert_equal :repeat, answer(tried, season_number: 2).failure
    assert_equal 1, plays.sole.card_season_ids.size
    assert_equal 1, answered_events
  end

  test "the puzzle's game is found through a newer season's edition of it" do
    pool = Game::DrawPool.current
    original = Game::DrawPool.method(:current)
    published = published_season!(number: 2)
    insert_edition!(@puzzle.card_season_id, season_id: published.id)

    Game::DrawPool.define_singleton_method(:current) { pool }
    assert answer(@answer_card.id, season_number: 2).success?
    assert_equal :found, game.state
  ensure
    Game::DrawPool.define_singleton_method(:current, original)
  end

  test "a slug or season outside the published catalog is refused and writes nothing" do
    draft = draft_season!(number: 5)
    insert_edition!(@puzzle.card_season_id, season_id: draft.id)

    assert_no_difference [ -> { plays.count }, -> { answered_events } ] do
      assert_equal :unknown_card, answer("no-such-game").failure
      assert_equal :unknown_card, answer(@answer_card.id, season_number: 9).failure
      assert_equal :unknown_card, answer(@answer_card.id, season_number: 5).failure
      assert_equal :unknown_card, answer(@answer_card.id, season_number: "x").failure
      assert_equal :unknown_card, answer(@answer_card.id, season_number: nil).failure
    end
  end

  test "an unrated edition is not a card to answer" do
    slug = wrong_slugs.first
    unrate!([ Catalog::PublishedCardSeasonId.call(slug:, season_number: 1) ])

    assert_equal :unknown_card, answer(slug).failure
  end

  test "another day's puzzle or an unknown token is refused" do
    yesterday = Game::DailyPixel::Draw.new.call(date: NOW.to_date - 1).value!

    assert_equal :not_today, answer(@answer_card.id, token: yesterday.token).failure
    assert_equal :not_today, answer(@answer_card.id, token: "z" * 24).failure
    assert_equal :not_today, answer(@answer_card.id, token: nil).failure
    assert_equal :not_today, answer(@answer_card.id, now: NOW + 1.day).failure
    assert_equal 0, plays.count
  end

  test "before the steps are stored the puzzle is not ready" do
    delete_pixel_steps!

    assert_equal :not_ready, answer(@answer_card.id).failure
    assert_equal 0, plays.count
  end

  test "a visitor or a banned player may not answer" do
    assert_equal :player_required, answer(@answer_card.id, player: nil).failure
  end

  test "each player has a game of their own, and a reload finds the attempts as left" do
    other = accounts_players(:moderator)
    answer(wrong_slugs.first)
    answer(wrong_slugs.second)

    assert_equal 2, game.attempts.size
    assert_equal 0, game(other).attempts.size
    assert_equal :playing, game(other).state
    assert_equal [ false, false ], game.attempts.map(&:hit)
    assert_equal 2, game.tried_card_ids.size
    assert_empty game(other).tried_card_ids
  end

  test "the attempts read in the locale" do
    answer("extra-game")

    assert_equal [ "Jeu en plus" ], game(locale: "fr").attempts.map(&:title)
    assert_equal [ "Extra Game" ], game(locale: "en").attempts.map(&:title)
  end

  test "no play before the first answer, and no puzzle means no game" do
    assert_equal :playing, game.state
    assert_equal 0, plays.count
    assert_nil Game::DailyPixel::Progress.call(player: @player, puzzle_token: "z" * 24, locale: "en")
  end

  def paris(hour, minute = 0, date: NOW.to_date) = ActiveSupport::TimeZone["Europe/Paris"].local(date.year, date.month, date.day, hour, minute).utc
  def capsules = Game::Pack.where(player_id: @player.id, kind: "pixel")
  def odds_at(gauge) = Game::PixelOdds.at(gauge)
  def collect(at = NOW) = Game::DailyPixel::CollectCapsule.new.call(player: @player, now: at)

  def find_after(misses, at)
    wrong_slugs.first(misses).each { assert answer(it, now: at - 1.minute).success? }
    assert answer(@answer_card.id, now: at).success?
  end

  test "a find stores the capsule's odds and creates no pack until it is collected" do
    find_after(0, paris(6, 30))

    assert_equal 0, capsules.count
    assert_nil plays.sole.capsule_pack_id
    assert_equal odds_at(10_000), plays.sole.odds
    assert_predicate game, :capsule_won?
    assert_not_predicate game, :capsule_collected?
  end

  test "a collected capsule is one Pixel pack of three cards at the stored odds in the special reserve" do
    find_after(0, paris(6, 30))
    assert collect(paris(6, 31)).success?

    pack = capsules.sole
    assert_equal [ "pixel", 3, true ], [ pack.kind, pack.card_season_ids.size, pack.available_at == paris(6, 31) ]
    assert_equal Game::DrawPool.current.season_id, pack.season_id
    assert_nil pack.opened_at
    assert_equal pack.id, plays.sole.capsule_pack_id
    assert_equal odds_at(10_000), plays.sole.odds
    assert_equal Game::DrawOdds::PIXEL_TOP.keys.sort, plays.sole.odds.keys.sort
    assert_includes Game::Reserve::KINDS.fetch("special"), pack.kind
    assert_predicate game, :capsule_collected?
  end

  test "the capsule's cards come from the whole published pool" do
    pool = Game::DrawPool.current
    find_after(0, paris(6, 30))
    collect

    assert_empty capsules.sole.card_season_ids - pool.tier_by_id.keys
  end

  test "the odds follow the Paris clock and the misses before the find" do
    { [ 0, paris(14) ] => 5_000, [ 2, paris(7) ] => 5_000, [ 0, paris(21) ] => 0, [ 0, paris(23, 30) ] => 0, [ 4, paris(6) ] => 0 }.each do |(misses, at), gauge|
      Game::PixelPlay.where(player_id: @player.id).delete_all
      Game::Pack.where(player_id: @player.id).delete_all
      find_after(misses, at)

      assert_equal odds_at(gauge), plays.sole.odds, "#{misses} misses at #{at}"
    end
    assert_equal Game::DrawOdds::REGULAR, odds_at(0)
  end

  test "an early find in summer time is at the top odds and a find at 21:00 Paris is at the floor" do
    summer = Date.new(2026, 7, 15)
    puzzle = Game::DailyPixel::Draw.new.call(date: summer).value!
    store_pixel_steps!(puzzle.card_season_id)
    slug = Catalog::CardViews.call([ puzzle.card_season_id ], locale: "en").fetch(puzzle.card_season_id).id

    assert answer(slug, token: puzzle.token, now: paris(7, date: summer)).success?
    assert_equal odds_at(10_000), plays.sole.odds
    plays.delete_all
    capsules.delete_all
    assert answer(slug, token: puzzle.token, now: paris(21, date: summer)).success?
    assert_equal odds_at(0), plays.sole.odds
  end

  test "five misses leave a consolation capsule at the regular odds, to collect like the won one" do
    wrong_slugs.first(5).each { assert answer(it).success? }

    assert_equal 0, capsules.count
    assert_nil plays.sole.capsule_pack_id
    assert_equal odds_at(0), plays.sole.odds
    assert_equal Game::DrawOdds::REGULAR, plays.sole.odds
    assert_equal :failed, game.state
    assert game.capsule_won?
    assert collect.success?
    assert_equal 1, capsules.count
  end

  test "a replay after the find grants nothing more" do
    find_after(0, paris(8))

    assert_no_difference -> { Game::Pack.count } do
      assert_equal :finished, answer(wrong_slugs.first, now: paris(9)).failure
      assert_equal :finished, right.failure
    end
  end

  test "the capsule's odds are kept when the top odds change" do
    find_after(1, paris(8))
    kept = plays.sole.odds

    original = Game::DrawOdds::PIXEL_TOP
    begin
      Game::DrawOdds.send(:remove_const, :PIXEL_TOP)
      Game::DrawOdds.const_set(:PIXEL_TOP, { 3 => 10_000 }.freeze)
      assert_equal kept, plays.sole.reload.odds
    ensure
      Game::DrawOdds.send(:remove_const, :PIXEL_TOP)
      Game::DrawOdds.const_set(:PIXEL_TOP, original)
    end
  end

  test "the event carries the odds and no pack, and a miss carries none" do
    answer(wrong_slugs.first, now: paris(8))
    answer(@answer_card.id, now: paris(8, 5))

    data = Rails.configuration.event_store.read.of_type(Game::DailyPixelAnswered).map(&:data)
    assert_equal [ false, false ], data.map { it.key?(:pack_token) }
    assert_nil data.first[:odds]
    assert_equal plays.sole.odds.transform_keys(&:to_s), data.last[:odds]
  end

  test "the progress tells a finished player the capsule's legendary odds" do
    assert_nil game.capsule_legendary_odds
    find_after(1, paris(8))

    assert_equal odds_at(10_000 - (480 - 420) * 10_000 / 840 - 2_500).fetch(5), game.capsule_legendary_odds
    assert game.capsule_won?
  end

  test "an unopened capsule of an earlier season is redrawn at its stored odds, keeping its kind and availability" do
    find_after(0, paris(6))
    plays.sole.update!(capsule_odds: { "5" => 10_000 })
    assert collect(paris(6)).success?
    pack = capsules.sole
    available_at = pack.available_at
    season = seed_card_seasons(distinct_scores(150))
    Catalog::PublishSeason.new.call(number: season.number, name_en: "Spring", name_fr: "Printemps").value!

    Game::HealBank.new.call(player: @player).value!

    pack.reload
    assert_equal [ "pixel", season.id, available_at ], [ pack.kind, pack.season_id, pack.available_at ]
    assert_equal [ 5 ] * 3, Catalog::CardSeasonTiers.call(pack.card_season_ids).values_at(*pack.card_season_ids)
  end

  test "the fortune counts the capsule at its odds when it is opened" do
    find_after(0, paris(6))
    plays.sole.update!(capsule_odds: { "5" => 10_000 })
    collect(paris(6))

    Game::OpenPack.new.call(player: @player).value!
    fortune = Game::Fortune.find_by!(player_id: @player.id, week_start: nil)

    assert_equal 1, fortune.pixel_packs
    assert_in_delta Game::LuckOdds.table({ 5 => 10_000 }, 3).points, fortune.expected_points, 1e-9
  end
end
