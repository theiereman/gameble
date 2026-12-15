require "test_helper"
require "support/catalog_seeds"
require "vips"
require_relative "../../catalog/test/support/card_seasons"
require_relative "../../catalog/test/support/catalog_cards"
require_relative "../../catalog/test/support/pixel_step_records"
require_relative "../../catalog/test/support/season_records"
require_relative "support/daily_pixel_records"

# Game::DailyPixel::Answer and Progress: five attempts at a card of the published catalog, compared by game, ended by
# the right game or the fifth miss, refused in every other case, and kept on the server.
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
    sides = Catalog::PixelSteps::STEPS.to_a
    Catalog::StorePixelSteps.new.call(card_season_id: @puzzle.card_season_id, pngs: sides.map { tiny_png(it) }, sides:).value!
    @answer_card = Catalog::CardViews.call([ @puzzle.card_season_id ], locale: "en").fetch(@puzzle.card_season_id)
  end

  def tiny_png(side) = Vips::Image.black(side, side).new_from_image([ 10, 20, 30 ]).cast(:uchar).copy(interpretation: :srgb).pngsave_buffer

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
    published = published_season!(number: 2)
    insert_edition!(@puzzle.card_season_id, season_id: published.id)

    assert answer(@answer_card.id, season_number: 2).success?
    assert_equal :found, game.state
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
end
