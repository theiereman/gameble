require "test_helper"

class AnnouncementsHelperTest < ActionView::TestCase
  include ExternalLinksHelper

  test "turns a url into an external link and keeps the trailing punctuation outside" do
    html = linked_announcement_message("Read https://example.com/news, then <b>play</b>")

    assert_includes html, %(target="_blank" class="announcement__link" href="https://example.com/news">)
    assert_includes html, "</a>, then &lt;b&gt;play&lt;/b&gt;"
  end
end
