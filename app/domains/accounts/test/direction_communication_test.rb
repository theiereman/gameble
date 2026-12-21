require "test_helper"

class Accounts::DirectionCommunicationTest < ActiveSupport::TestCase
  KEYS = %w[alpha bravo charlie delta echo foxtrot golf].freeze
  START = Time.utc(2026, 12, 1)

  def rotation = Accounts::CommunicationRotation.new(KEYS)

  def day_keys(day) = [ 0, 6, 12, 18 ].map { |hour| rotation.key_at(START + day.days + hour.hours) }

  test "over 100 days every window differs from the one before it, across cycle boundaries too" do
    sequence = (0...100).flat_map { |day| day_keys(day) }

    sequence.each_cons(2) { |before, after| assert_not_equal before, after }
  end

  test "the window starts at the last six-hour boundary of the UTC day" do
    assert_equal Time.utc(2026, 12, 16, 12), Accounts::DirectionCommunication.window_start(Time.utc(2026, 12, 16, 17, 59, 59))
    assert_equal Time.utc(2026, 12, 16, 18), Accounts::DirectionCommunication.window_start(Time.utc(2026, 12, 16, 18))
  end

  test "each cycle of the library uses every message once" do
    window = Accounts::CommunicationRotation::WINDOW
    cycles = (0...50).map { |cycle| KEYS.each_index.map { |step| rotation.key_at(Time.at((cycle * KEYS.size + step) * window)) } }

    cycles.each { |cycle| assert_equal KEYS, cycle.sort }
  end

  test "a window gives one message from its first second to its last" do
    window = START + 12.hours

    assert_equal rotation.key_at(window), rotation.key_at(window + 6.hours - 1.second)
    assert_not_equal rotation.key_at(window), rotation.key_at(window + 6.hours)
  end

  test "the same keys give the same order on any instance" do
    assert_equal day_keys(3), Accounts::CommunicationRotation.new(KEYS.reverse).then { |other| [ 0, 6, 12, 18 ].map { |hour| other.key_at(START + 3.days + hour.hours) } }
  end

  test "a library of one or two messages still alternates and an empty one gives nothing" do
    pair = Accounts::CommunicationRotation.new(%w[a b])

    assert_equal %w[a b a b], (0..3).map { |step| pair.key_at(START + (step * 6).hours) }
    assert_nil Accounts::CommunicationRotation.new([]).key_at(START)
  end

  test "the window is the same message in both languages and the text follows the locale" do
    time = START + 6.hours

    french = Accounts::DirectionCommunication.at(time, locale: :fr)
    english = Accounts::DirectionCommunication.at(time, locale: :en)

    assert_equal french.key, english.key
    assert_equal I18n.t("communications.daily.#{french.key}", locale: :fr), french.text
    assert_equal I18n.t("communications.daily.#{english.key}", locale: :en), english.text
    assert_not_equal french.text, english.text
  end

  test "every message exists in both languages" do
    assert_operator Accounts::DirectionCommunication.keys.size, :>=, 5
    assert_equal Accounts::DirectionCommunication.keys.sort, I18n.t("communications.daily", locale: :fr).keys.map(&:to_s).sort
  end

  test "the personal window is the midday one and only that one" do
    day = Time.utc(2026, 12, 16)

    assert_equal [ false, false, true, false ], [ 0, 6, 12, 18 ].map { Accounts::DirectionCommunication.personal_window?(day + it.hours + 30.minutes) }
    assert Accounts::DirectionCommunication.personal_window?(day + 12.hours)
    assert Accounts::DirectionCommunication.personal_window?(day + 18.hours - 1.second)
    assert_not Accounts::DirectionCommunication.personal_window?(day + 18.hours)
  end
end
