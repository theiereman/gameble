require "test_helper"

class Game::PersonalTemplatesTest < ActiveSupport::TestCase
  QUIET = {
    capsules_this_week: 10, capsules_last_week: 10, index: 100, rank: 5, ranked_count: 40, unlucky_weeks_in_a_row: 0,
    daily_bonus_streak: 12, broken_streak: nil, broken_streak_ended_days_ago: nil, days_since_last_seen: 9, account_age_days: 3,
    very_rare_card: Game::PlayerWeekFacts::VeryRareCard.new(title: "Tunic", tier: 4), days_into_week: 3
  }.freeze

  Colleague = Struct.new(:id)

  def facts(**overrides) = Game::PlayerWeekFacts::Facts.new(**QUIET, **overrides)

  def situations = Game::PlayerSituation::PRECEDENCE

  def raw_library(locale: :fr)
    situations.flat_map do |situation|
      Game::PersonalTemplates::REGISTERS.flat_map do |register|
        Game::PersonalTemplates.library(situation, register, locale:).map { |mechanism, text| [ situation, register, mechanism, text ] }
      end
    end
  end

  def offered(situation, **overrides)
    Game::PersonalTemplates.call(situation, facts(**overrides), locale: :fr, player: Colleague.new(7), now: Time.utc(2026, 12, 16))
  end

  def text_with(situation, slot, **overrides)
    offered(situation, **overrides).find { it.text.include?(slot) }&.text
  end

  test "a template with a digit, an unknown slot, three slots or more than twenty-eight words is rejected" do
    assert_equal [ :digit ], Game::PersonalTemplates.violations("Vous avez 3 jours.")
    assert_equal [ :unknown_slot ], Game::PersonalTemplates.violations("Bonjour %{prenom}.")
    assert_equal [ :too_many_slots ], Game::PersonalTemplates.violations("%{capsules} %{serie} %{rang}")
    assert_equal [ :too_long ], Game::PersonalTemplates.violations(([ "mot" ] * 29).join(" "))
    assert_empty Game::PersonalTemplates.violations(([ "mot" ] * 27).join(" ") + " %{capsules}")
  end

  test "every template of the French library is valid" do
    assert_operator raw_library.size, :>=, 239
    raw_library.each { |situation, register, mechanism, text| assert_empty Game::PersonalTemplates.violations(text), "#{situation} #{register} #{mechanism}" }
  end

  test "all fourteen situations have templates in both registers" do
    assert_equal 14, situations.size
    situations.each do |situation|
      Game::PersonalTemplates::REGISTERS.each do |register|
        assert_not_empty Game::PersonalTemplates.library(situation, register, locale: :fr), "#{situation} #{register}"
      end
    end
  end

  test "mechanisms are unique inside a situation and register and are snake_case English names" do
    raw_library.group_by { |situation, register, _, _| [ situation, register ] }.each_value do |rows|
      names = rows.map { it[2] }
      assert_equal names.uniq, names
      names.each { assert_match(/\A[a-z]+(_[a-z]+)*\z/, it) }
    end
  end

  test "capsules are written with their unit in the singular, plural and zero forms" do
    assert_includes text_with(:very_rare_card, "capsule", capsules_this_week: 0), "aucune capsule"
    assert_includes text_with(:very_rare_card, "capsule", capsules_this_week: 1), "1 capsule"
    assert_includes text_with(:very_rare_card, "capsule", capsules_this_week: 22), "22 capsules"
  end

  test "days agree with their count for the streak, the absence and the account age" do
    assert_includes text_with(:long_streak, "11 jours", daily_bonus_streak: 11), "11 jours"
    assert_includes text_with(:return_after_absence, "9 jours"), "9 jours"
    assert_includes text_with(:return_after_absence, "1 jour", days_since_last_seen: 1), "1 jour"
    assert_includes text_with(:new_player, "3 jours"), "3 jours"
    assert_includes text_with(:new_player, "1 jour", account_age_days: 1), "1 jour"
  end

  test "the broken streak is quoted for the streak slot" do
    assert_includes text_with(:broken_streak, "9 jours", daily_bonus_streak: 0, broken_streak: 9), "9 jours"
  end

  test "the Chattometre index is signed and the rank is quoted against the ranked players" do
    assert_includes text_with(:very_lucky, "-312", index: -312), "-312"
    assert_includes text_with(:very_lucky, "+312", index: 312), "+312"
    assert_includes text_with(:very_lucky, "12e sur 40", rank: 12), "12e sur 40"
    assert_includes text_with(:very_lucky, "1er sur 40", rank: 1), "1er sur 40"
  end

  test "the card title and last week's capsules fill their slots" do
    assert_includes text_with(:very_rare_card, "Tunic"), "Tunic"
    assert_includes text_with(:heavy_opener, "7 capsules", capsules_last_week: 7), "7 capsules"
  end

  test "the colleague is a fictional agent, stable for a player within a week" do
    text = text_with(:return_after_absence, "Agent")
    assert_match(/Agent \d{4}/, text)
    again = Game::PersonalTemplates.call(:return_after_absence, facts, locale: :fr, player: Colleague.new(7), now: Time.utc(2026, 12, 18))
    assert_equal offered(:return_after_absence).map(&:text), again.map(&:text)
    other_week = Game::PersonalTemplates.call(:return_after_absence, facts, locale: :fr, player: Colleague.new(7), now: Time.utc(2026, 12, 23))
    assert_not_equal offered(:return_after_absence).map(&:text), other_week.map(&:text)
  end

  test "a template whose slot has no fact is not offered" do
    with_card = offered(:very_rare_card)
    without_card = offered(:very_rare_card, very_rare_card: nil)
    assert_operator without_card.size, :<, with_card.size
    without_card.each { assert_not_includes it.text, "Tunic" }
    assert_empty offered(:very_lucky, index: nil, rank: nil).select { it.text.include?("%{") }
    assert_operator offered(:very_lucky, index: nil).size, :<, offered(:very_lucky).size
    assert_empty Game::PersonalTemplates.call(:very_lucky, nil, locale: :fr)
    no_player = Game::PersonalTemplates.call(:return_after_absence, facts, locale: :fr)
    assert_operator no_player.size, :<, offered(:return_after_absence).size
  end

  test "no offered text keeps a placeholder" do
    situations.each { |situation| offered(situation).each { assert_no_match(/%\{/, it.text) } }
  end

  def english_offered(situation, **overrides)
    Game::PersonalTemplates.call(situation, facts(**overrides), locale: :en, player: Colleague.new(7), now: Time.utc(2026, 12, 16))
  end

  def english_text_with(situation, fragment, **overrides)
    english_offered(situation, **overrides).find { it.text.include?(fragment) }&.text
  end

  def flatten_keys(locale)
    situations.flat_map do |situation|
      Game::PersonalTemplates::REGISTERS.flat_map do |register|
        Game::PersonalTemplates.library(situation, register, locale:).keys.map { [ situation, register, it ] }
      end
    end
  end

  test "all fourteen situations have English templates in both registers" do
    situations.each do |situation|
      Game::PersonalTemplates::REGISTERS.each do |register|
        assert_not_empty Game::PersonalTemplates.library(situation, register, locale: :en), "#{situation} #{register}"
      end
    end
  end

  test "every template of the English library is valid" do
    assert_operator raw_library(locale: :en).size, :>=, 239
    raw_library(locale: :en).each { |situation, register, mechanism, text| assert_empty Game::PersonalTemplates.violations(text), "#{situation} #{register} #{mechanism}" }
  end

  test "each French template has an English twin and the other way round" do
    assert_equal flatten_keys(:fr).sort_by(&:to_s), flatten_keys(:en).sort_by(&:to_s)
  end

  test "an English template uses the same slots as its French twin" do
    raw_library(locale: :fr).each do |situation, register, mechanism, text|
      english = Game::PersonalTemplates.library(situation, register, locale: :en).fetch(mechanism)
      assert_equal Game::PersonalTemplates.slots_in(text).sort, Game::PersonalTemplates.slots_in(english).sort, "#{situation} #{register} #{mechanism}"
    end
  end

  test "a new player's capsules are this week's count, never worded as a total" do
    claims = { fr: /total|au compteur|depuis votre arrivée/i, en: /total|to date|since you arrived/i }

    claims.each do |locale, claim|
      %i[direction family].each do |register|
        Game::PersonalTemplates.library(:new_player, register, locale:).each do |mechanism, text|
          next unless Game::PersonalTemplates.slots_in(text).include?(:capsules)

          assert_no_match claim, text, "#{locale} #{register} #{mechanism}"
        end
      end
    end
  end

  test "English capsules are written in the zero, singular and plural forms" do
    assert_includes english_text_with(:very_rare_card, "capsule", capsules_this_week: 0), "no capsule"
    assert_includes english_text_with(:very_rare_card, "capsule", capsules_this_week: 1), "1 capsule"
    assert_includes english_text_with(:very_rare_card, "capsule", capsules_this_week: 22), "22 capsules"
  end

  test "English days agree with their count" do
    assert_includes english_text_with(:return_after_absence, "1 day", days_since_last_seen: 1), "1 day"
    assert_includes english_text_with(:return_after_absence, "9 days"), "9 days"
    assert_includes english_text_with(:new_player, "1 day", account_age_days: 1), "1 day"
  end

  test "the English rank is an ordinal against the ranked players" do
    { 1 => "1st", 2 => "2nd", 3 => "3rd", 4 => "4th", 11 => "11th", 12 => "12th", 13 => "13th", 21 => "21st", 22 => "22nd", 101 => "101st" }.each do |rank, ordinal|
      assert_includes english_text_with(:very_lucky, "of 40", rank:), "#{ordinal} of 40"
    end
  end

  test "the English index is signed and the agent and card fill their slots" do
    assert_includes english_text_with(:very_lucky, "-312", index: -312), "-312"
    assert_includes english_text_with(:very_lucky, "+312", index: 312), "+312"
    assert_match(/Agent \d{4}/, english_text_with(:return_after_absence, "Agent"))
    assert_includes english_text_with(:very_rare_card, "Tunic"), "Tunic"
  end

  test "no offered English text keeps a placeholder" do
    situations.each { |situation| english_offered(situation).each { assert_no_match(/%\{/, it.text) } }
  end
end
