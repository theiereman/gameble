require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "the local time patterns follow the page's language" do
    assert_equal "%{hour}:%{minute}", I18n.with_locale(:en) { local_time_patterns[:local_time_clock] }
    assert_equal "%{day} à %{clock}", I18n.with_locale(:fr) { local_time_patterns[:local_time_with_weekday] }
    assert_equal "%{day} %{clock}", I18n.with_locale(:en) { local_time_patterns[:local_time_with_weekday] }
  end
end
