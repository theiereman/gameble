require "test_helper"

class BrotherhoodHelperTest < ActionView::TestCase
  def trend(count, last_week) = I18n.with_locale(:fr) { brotherhood_trend(count, last_week) }
  def shown(count, last_week) = Nokogiri::HTML.fragment(trend(count, last_week)).at("[aria-hidden]").text

  test "a rising week reads its rounded rise, a falling one its fall, an equal one zero" do
    assert_equal "▲ +12 %", shown(58, 52)
    assert_equal "▼ −50 %", shown(1, 2)
    assert_equal "= 0 %", shown(7, 7)
    assert_includes trend(58, 52), "brotherhood-week__trend--up"
    assert_includes trend(58, 52), "en hausse de 12 % par rapport à la semaine passée"
  end

  test "a week after one at zero has no trend" do
    assert_nil trend(3, 0)
  end
end
