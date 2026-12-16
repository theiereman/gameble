require "test_helper"

class Accounts::AnnouncementEventsTest < ActiveSupport::TestCase
  test "an event is its kind and its subject" do
    assert_equal "season_published:3", Accounts::AnnouncementEvents.event("season_published", 3)
    assert Accounts::AnnouncementEvents.known?("season_published:3")
  end

  test "an unregistered kind or a malformed subject is unknown" do
    assert_not Accounts::AnnouncementEvents.known?("market_opened:3")
    assert_not Accounts::AnnouncementEvents.known?("season_published:")
    assert_not Accounts::AnnouncementEvents.known?("season_published:x")
    assert_nil Accounts::AnnouncementEvents.fallback("market_opened:3")
  end

  test "a registered kind has a fallback that fits the limit in both languages, with no name and no figure" do
    fallback = Accounts::AnnouncementEvents.fallback("season_published:3")

    fallback.each_value do |text|
      assert Accounts::ExceptionalCommunication.valid_text?(text), text
      assert_no_match(/\d/, text)
    end
    assert_match(/Direction/, fallback[:french])
    assert_match(/Management/, fallback[:english])
  end

  test "every registered kind has a fallback in both locales" do
    Accounts::AnnouncementEvents::FALLBACK_KEYS.each_value do |key|
      %i[fr en].each { assert I18n.exists?(key, it), "#{key} in #{it}" }
    end
  end
end
