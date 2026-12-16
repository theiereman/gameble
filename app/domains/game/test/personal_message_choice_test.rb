require "test_helper"

class Game::PersonalMessageChoiceTest < ActiveSupport::TestCase
  WINDOW = Time.utc(2026, 12, 16)
  FACTS = Game::PlayerWeekFacts::Facts.new(
    capsules_this_week: 10, capsules_last_week: 10, index: 100, rank: 5, ranked_count: 40, unlucky_weeks_in_a_row: 0,
    daily_bonus_streak: 12, broken_streak: nil, broken_streak_ended_days_ago: nil, days_since_last_seen: 1, account_age_days: 3,
    very_rare_card: nil, days_into_week: 3
  )

  setup do
    @hugo = accounts_players(:player)
    @max = accounts_players(:moderator)
  end

  def choose(player = @hugo, facts: FACTS, window_start: WINDOW, locale: :fr, **options)
    Game::PersonalMessageChoice.call(player:, facts:, window_start:, locale:, **options)
  end

  def offered(player = @hugo, facts: FACTS)
    situation = Game::PlayerSituation.call(facts)
    Game::PersonalTemplates.call(situation, facts, locale: :fr, player:, now: WINDOW)
  end

  def mechanism_of(template) = Game::PersonalMessageChoice::Mechanism.new(template.situation, template.register, template.mechanism)

  def see(player, template, at:)
    Game::PersonalMessageView.create!(player_id: player.id, situation: template.situation, register: template.register, mechanism: template.mechanism, seen_at: at)
  end

  test "a reload inside the window gives the same message, even once it has been recorded" do
    first = choose
    see(@hugo, first, at: WINDOW + 1.hour)

    assert_equal first, choose
    assert_equal first, choose(window_start: WINDOW)
  end

  test "a mechanism seen in the last seven days is not chosen again" do
    chosen = []
    8.times do |day|
      window = WINDOW + day.days
      template = choose(window_start: window)
      assert_not_includes chosen.last(7).map { mechanism_of(it) }, mechanism_of(template)
      chosen << template
      see(@hugo, template, at: window + 2.hours)
    end
  end

  test "two players can be offered the same mechanism while one player is not offered it twice in the week" do
    all = offered
    assert_operator all.size, :>, 8
    all.first(all.size - 1).each { see(@hugo, it, at: WINDOW - 2.days) }

    assert_equal all.last, choose(@hugo)
    assert_includes offered(@max).map { mechanism_of(it) }, mechanism_of(choose(@hugo))

    see(@max, all.last, at: WINDOW - 1.day)
    assert_not_equal mechanism_of(all.last), mechanism_of(choose(@max))
    assert_equal mechanism_of(all.last), mechanism_of(choose(@hugo))
  end

  test "seen more than seven days ago no longer counts" do
    offered.each { see(@hugo, it, at: WINDOW - 8.days) }

    assert_includes offered, choose
  end

  test "when every mechanism was seen within the week, the least recently seen one is chosen" do
    all = offered
    all.each_with_index { |template, index| see(@hugo, template, at: WINDOW - 6.days + index.minutes) }

    assert_equal all.first, choose
  end

  test "the choice is given the seen set rather than reading it" do
    all = offered
    seen = all.first(all.size - 1).to_h { [ mechanism_of(it), WINDOW - 1.day ] }

    assert_equal all.last, choose(seen:)
  end

  test "an English player is offered an English message" do
    message = choose(locale: :en)

    assert_not_nil message
    assert_includes Game::PersonalTemplates.library(message.situation, message.register, locale: :en).keys, message.mechanism
  end

  test "without facts there is no message" do
    assert_nil choose(facts: nil)
  end

  test "the history keeps the latest sight of each mechanism within its span" do
    template = offered.first
    see(@hugo, template, at: WINDOW - 3.days)
    see(@hugo, template, at: WINDOW - 1.day)
    see(@hugo, template, at: WINDOW + 1.hour)
    see(@max, template, at: WINDOW - 2.days)

    history = Game::PersonalMessageHistory.call(@hugo, from: WINDOW - 7.days, before: WINDOW)

    assert_equal({ mechanism_of(template) => WINDOW - 1.day }, history)
  end
end
