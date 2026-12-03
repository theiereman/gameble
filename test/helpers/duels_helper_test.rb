require "test_helper"

class DuelsHelperTest < ActionView::TestCase
  include DuelsHelper
  include DuelProfileHelper

  Screen = Struct.new(:outcome, :score, :other_score, :margin_gap, :opponent) do
    def decided_on_margin? = score == other_score && outcome != :draw
  end

  Friend = Struct.new(:persona_name) do
    def removed? = false
  end

  def screen(outcome, score, other_score, margin_gap = 0) = Screen.new(outcome, score, other_score, margin_gap, Friend.new("Hugo"))

  test "the result is spoken with the score, and the margin that decided equal scores" do
    assert_equal "Win against Hugo, 6 to 4", duel_result_spoken(screen(:win, 6, 4, 8))
    assert_equal "Draw with Hugo, 5 to 5", duel_result_spoken(screen(:draw, 5, 5))
    assert_equal "Loss against Hugo, 5 to 5, decided on the margin of 12 percentile points", duel_result_spoken(screen(:loss, 5, 5, BigDecimal("-12")))
    I18n.with_locale(:fr) do
      assert_equal "Victoire contre Hugo, 5 à 5, départagée à l'écart de 12 points de centile", duel_result_spoken(screen(:win, 5, 5, BigDecimal("12")))
    end
  end

  test "a banned or deleted opponent, or none, reads anonymous in the result" do
    removed = [ nil, Accounts::Player.new(persona_name: "Hugo", banned_at: Time.current), Accounts::Player.new(deleted_at: Time.current) ]
    anonymous = I18n.t("player_name.anonymous")

    removed.each do |opponent|
      assert_equal "Win against #{anonymous}, 6 to 4", duel_result_spoken(Screen.new(:win, 6, 4, 8, opponent))
      assert_not_includes duel_plain_name(opponent), "Hugo"
    end
  end

  test "a direction in a sentence keeps its capital in English and takes a small letter in French" do
    assert_equal "Oldest", duel_direction_inline(:release, :low)
    I18n.with_locale(:fr) { assert_equal "la plus ancienne", duel_direction_inline(:release, :low) }
  end

  test "the record's bar shares every segment out by largest remainder, and stays an empty track with no duel" do
    segments = duel_record_segments(Game::DuelRecord::Record.new(wins: 14, losses: 9, draws: 2))

    assert_equal RECORD_SEGMENTS, segments.size
    assert_equal({ wins: 34, losses: 21, draws: 5 }, segments.tally)
    assert_equal %i[wins losses draws], segments.uniq
    assert_equal [ :none ] * RECORD_SEGMENTS, duel_record_segments(Game::DuelRecord::Record.new(wins: 0, losses: 0, draws: 0))
  end

  test "a deck's figures read as the deck editor's, in the locale's numbers" do
    stats = DeckStats.new(hit: 0.5649, damage: 3.25, dodge: 0.4, defence: 2.0)

    assert_equal({ hit: "56%", damage: "3.3", dodge: "40%", defence: "2.0" }, deck_row_stats(stats))
    I18n.with_locale(:fr) { assert_equal "3,3", deck_row_stats(stats)[:damage] }
  end
end
