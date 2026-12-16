require "test_helper"
require "support/game_packs"
require_relative "support/daily_bonuses"
require_relative "../../accounts/test/support/player_records"

class Game::PlayerWeekFactsTest < ActiveSupport::TestCase
  include GamePacks
  include DailyBonuses
  include PlayerRecords

  MONDAY = Time.utc(2026, 11, 9)
  NOW = MONDAY + 3.days + 12.hours

  setup { @player = create_player(steam_id: "76561197960500001") }

  def facts(player = @player, now: NOW, locale: :en) = Game::PlayerWeekFacts.call(player, locale:, now:)

  def tally(player, week_start, capsules: 1, z_score: 1.0)
    Game::Fortune.create!(player_id: player.id, week_start:, regular_packs: capsules, actual_points: (z_score * 100).round, expected_points: 0,
      variance: 10_000)
  end

  def claim_days(player, days)
    days.each { |day| record_daily_bonus_claim(player, day:, pack: create_pack(player, kind: :bonus)) }
  end

  def days_back(from, count) = Array.new(count) { from - it }

  def today = MONDAY.to_date + 3

  test "capsules are counted per UTC week, every kind together" do
    tally(@player, MONDAY.to_date, capsules: 4).update!(bonus_packs: 2, pixel_packs: 1)
    tally(@player, MONDAY.to_date - 7, capsules: 9)

    assert_equal [ 7, 9 ], [ facts.capsules_this_week, facts.capsules_last_week ]
  end

  test "the week turns on Monday at midnight UTC" do
    tally(@player, MONDAY.to_date, capsules: 2)
    tally(@player, MONDAY.to_date - 7, capsules: 5)

    last_second = facts(now: MONDAY - 1.second)
    first_second = facts(now: MONDAY)

    assert_equal [ 5, 0 ], [ last_second.capsules_this_week, last_second.capsules_last_week ]
    assert_equal [ 2, 5 ], [ first_second.capsules_this_week, first_second.capsules_last_week ]
  end

  test "a week with no capsule has a count of zero and no index, rank or number ranked" do
    result = facts

    assert_equal [ 0, 0 ], [ result.capsules_this_week, result.capsules_last_week ]
    assert_equal [ nil, nil, nil ], [ result.index, result.rank, result.ranked_count ]
  end

  test "the index and rank are the Chattomètre's among the ranked players" do
    other = create_player(steam_id: "76561197960500002")
    hidden = create_player(steam_id: "76561197960500003", visibility: :private)
    tally(other, MONDAY.to_date, z_score: 3.0)
    tally(hidden, MONDAY.to_date, z_score: 5.0)
    tally(@player, MONDAY.to_date, z_score: 1.0)

    standing = Game::FortuneStanding.call(@player, period: :week, now: NOW)

    assert_equal [ standing.index, 2, 2 ], [ facts.index, facts.rank, facts.ranked_count ]
    assert_equal Game::FortuneScale.of(1.0), facts.index
  end

  test "a streak alive today or yesterday is the current daily bonus streak" do
    claim_days(@player, days_back(today, 3))
    assert_equal [ 3, nil ], [ facts.daily_bonus_streak, facts.broken_streak ]

    Game::DailyBonusClaim.where(player_id: @player.id, day: today).delete_all
    assert_equal [ 2, nil ], [ facts.daily_bonus_streak, facts.broken_streak ]
  end

  test "a streak of seven days or more that ended recently is a broken streak" do
    claim_days(@player, days_back(today - 2, 7))

    assert_equal [ 0, 7, 2 ], [ facts.daily_bonus_streak, facts.broken_streak, facts.broken_streak_ended_days_ago ]
  end

  test "a short streak, an old break or no claim is no broken streak" do
    assert_equal [ 0, nil ], [ facts.daily_bonus_streak, facts.broken_streak ]

    claim_days(@player, days_back(today - 2, 6))
    assert_equal [ 0, nil ], [ facts.daily_bonus_streak, facts.broken_streak ]

    forget_daily_bonus_claims!
    claim_days(@player, days_back(today - 10, 8))
    assert_nil facts.broken_streak

    forget_daily_bonus_claims!
    claim_days(@player, days_back(today - 9, 8))
    assert_equal 8, facts.broken_streak
  end

  test "only the latest run counts, and a gap of one day splits runs" do
    claim_days(@player, days_back(today, 2) + days_back(today - 3, 10))

    assert_equal [ 2, nil ], [ facts.daily_bonus_streak, facts.broken_streak ]
  end

  test "days since last seen count from the latest pack or bonus claim before today, whatever the last seen time says" do
    @player.update_columns(last_seen_at: NOW, created_at: MONDAY - 40.days)
    create_pack(@player, opened_at: NOW - 10.days)

    assert_equal [ 10, 43 ], [ facts.days_since_last_seen, facts.account_age_days ]
    assert_nil facts(create_player(steam_id: "76561197960500004")).days_since_last_seen
  end

  test "activity today does not move the days since last seen, so it is stable all day" do
    create_pack(@player, opened_at: NOW - 10.days)
    create_pack(@player, opened_at: MONDAY + 3.days + 1.hour)
    claim_days(@player, [ today ])

    assert_equal 10, facts.days_since_last_seen
    assert_equal 10, facts(now: MONDAY + 3.days + 23.hours).days_since_last_seen
  end

  test "a bonus claim counts as activity when it is the latest" do
    create_pack(@player, opened_at: NOW - 10.days)
    claim_days(@player, [ today - 4 ])

    assert_equal 4, facts.days_since_last_seen
  end

  test "days into the week count whole UTC days from Monday" do
    assert_equal [ 0, 3, 6 ], [ facts(now: MONDAY).days_into_week, facts.days_into_week, facts(now: MONDAY + 6.days + 23.hours).days_into_week ]
  end

  test "the latest very rare card of the week is named in the player's language, and the best cards of earlier weeks do not count" do
    ids = %i[common_card_one rare_card_one portal_one legendary_card_one].index_with { catalog_card_seasons(it).id }
    create_pack(@player, cards: [ ids[:common_card_one], ids[:legendary_card_one], ids[:rare_card_one], ids[:portal_one], ids[:common_card_one] ],
      opened_at: MONDAY + 1.hour)
    create_pack(@player, cards: Array.new(5, ids[:common_card_one]), opened_at: MONDAY + 2.hours)
    create_pack(@player, cards: Array.new(5, ids[:legendary_card_one]), opened_at: MONDAY - 1.second)

    assert_equal [ "Portal", 4 ], facts.very_rare_card.then { [ it.title, it.tier ] }
    assert_equal "Portal", facts(locale: :fr).very_rare_card.title

    create_pack(@player, cards: Array.new(5, ids[:legendary_card_one]), opened_at: MONDAY + 2.days)
    assert_equal [ "Golden Crown", 5 ], facts.very_rare_card.then { [ it.title, it.tier ] }
    assert_equal "Couronne d'or", facts(locale: :fr).very_rare_card.title
  end

  test "a very rare card without a title in the language gives way to the next nameable one" do
    portal = catalog_card_seasons(:portal_one)
    crown = catalog_card_seasons(:legendary_card_one)
    create_pack(@player, cards: [ portal.id, crown.id, *Array.new(3, catalog_card_seasons(:common_card_one).id) ], opened_at: MONDAY + 1.hour)
    catalog_card_texts(:legendary_card_fr).delete

    assert_equal "Portal", facts(locale: :fr).very_rare_card.title
    assert_equal "Golden Crown", facts(locale: :en).very_rare_card.title
  end

  test "a claim dated after today and a last-seen date after now do not count" do
    claim_days(@player, [ today + 1, today + 2 ])
    @player.update_columns(last_seen_at: NOW + 2.days)

    assert_equal [ 0, nil, nil ], [ facts.daily_bonus_streak, facts.broken_streak, facts.days_since_last_seen ]
  end

  test "no very rare card when the week had none or none is yet opened" do
    create_pack(@player, cards: Array.new(5, catalog_card_seasons(:rare_card_one).id), opened_at: MONDAY + 1.hour)
    create_pack(@player, cards: Array.new(5, catalog_card_seasons(:legendary_card_one).id))

    assert_nil facts.very_rare_card
  end

  test "unlucky weeks in a row count back from this week, or from last week when this week has no tally" do
    tally(@player, MONDAY.to_date - 21, z_score: 1.0)
    tally(@player, MONDAY.to_date - 14, z_score: -1.0)
    tally(@player, MONDAY.to_date - 7, z_score: -0.5)
    assert_equal 2, facts.unlucky_weeks_in_a_row

    tally(@player, MONDAY.to_date, z_score: -2.0)
    assert_equal 3, facts.unlucky_weeks_in_a_row

    Game::Fortune.find_by!(player_id: @player.id, week_start: MONDAY.to_date).update!(actual_points: 200)
    assert_equal 0, facts.unlucky_weeks_in_a_row
  end

  test "a week without a tally breaks the run of unlucky weeks" do
    tally(@player, MONDAY.to_date, z_score: -1.0)
    tally(@player, MONDAY.to_date - 21, z_score: -1.0)

    assert_equal 1, facts.unlucky_weeks_in_a_row
  end

  test "a player the board does not list yields no facts at all, whatever they did this week" do
    banned, erased, hidden, friends = Array.new(4) { |index| create_player(steam_id: "7656119796050011#{index}") }
    [ banned, erased, hidden, friends ].each { tally(it, MONDAY.to_date) }
    ban_straight!([ banned.id ])
    erase_straight!([ erased.id ])
    force_visibility(hidden, :private)
    force_visibility(friends, :friends_only)

    assert_equal [ nil, nil, nil ], [ banned, erased, hidden ].map { facts(it) }
    assert_not_nil facts(friends)
    assert_nil facts(nil)
  end

  test "a bot yields no facts" do
    bot = create_player(steam_id: "76561197960500005", bot_of_id: @player.id)
    tally(bot, MONDAY.to_date)

    assert_nil facts(bot)
  end

  test "the facts are those of the player asked for and hold no name or id" do
    other = create_player(steam_id: "76561197960500006")
    tally(other, MONDAY.to_date, capsules: 8)
    claim_days(other, days_back(today, 5))

    mine = facts

    assert_equal [ 0, 0 ], [ mine.capsules_this_week, mine.daily_bonus_streak ]
    assert_equal [ 8, 5 ], [ facts(other).capsules_this_week, facts(other).daily_bonus_streak ]
    assert_predicate mine, :frozen?
    assert_empty Game::PlayerWeekFacts::Facts.members & %i[player player_id name token steam_id persona_name]
  end
end
