require "test_helper"

class Accounts::CommunicationLibraryTest < ActiveSupport::TestCase
  LIBRARY_SIZE = 80
  def keys = Accounts::DirectionCommunication.keys

  def texts_in(locale) = keys.map { |key| I18n.t("communications.daily.#{key}", locale:) }

  test "the library holds eighty messages" do
    assert_equal LIBRARY_SIZE, keys.size
    assert_equal keys.uniq, keys
  end

  test "every message has a text in both languages and the two locales hold the same keys" do
    I18n.t("communications.daily", locale: :fr).keys.map(&:to_s).then { |french| assert_equal keys.sort, french.sort }

    %i[en fr].each do |locale|
      texts_in(locale).each { |text| assert text.is_a?(String) && text.strip.present? }
      assert_equal LIBRARY_SIZE, texts_in(locale).uniq.size
    end
  end

  test "a cycle of eighty windows shows each message once and the next cycle never repeats across the boundary" do
    window = Accounts::CommunicationRotation::WINDOW
    shown = (0...(LIBRARY_SIZE * 3)).map { |step| Accounts::DirectionCommunication.at(Time.at(step * window)).key }

    shown.each_slice(LIBRARY_SIZE) { |cycle| assert_equal keys.sort, cycle.sort }
    shown.each_cons(2) { |before, after| assert_not_equal before, after }
  end
end
