require "application_system_test_case"
require_relative "../support/active_titles"

# The layout of the service star; what it says is asserted by its controller test.
class ServiceStarTest < ApplicationSystemTestCase
  include ActiveTitles

  PHONE = [ 360, 740 ].freeze

  setup do
    @member = accounts_players(:player)
    claim_bonus_days(@member, 1)
    Game::Services::KEYS.each_with_index do |service, index|
      give_grade!(@member, service, 4)
      standing!(@member, service, figure: 1_000_000 + index, percentile: 90 + index)
    end
    seat!("strategy", 1, @member)
    wear_service!(@member, "exchanges")
  end

  def post_lines
    evaluate_script(<<~JS)
      Array.from(document.querySelectorAll(".service-star__post")).map((cell) => {
        const tops = new Set();
        const walker = document.createTreeWalker(cell, NodeFilter.SHOW_TEXT);
        for (let node = walker.nextNode(); node; node = walker.nextNode()) {
          if (!node.textContent.trim()) continue;
          const range = document.createRange();
          range.selectNodeContents(node);
          Array.from(range.getClientRects()).forEach((rect) => tops.add(Math.round(rect.top)));
        }
        return { lines: tops.size, clipped: cell.scrollWidth > cell.clientWidth + 1 };
      })
    JS
  end

  def assert_every_title_on_one_line
    eventually("every post title should sit on one line, unclipped") { post_lines.all? { it["lines"] == 1 && !it["clipped"] } }
  end

  test "every post title stays on one line in the dialog on a desktop" do
    visit brother_services_path(locale: :fr, token: @member.token)

    assert_selector ".service-star__post", count: 5
    assert_every_title_on_one_line
  end

  test "every post title stays on one line in the sheet on a phone" do
    resize_to(*PHONE)
    visit brother_services_path(locale: :fr, token: @member.token)

    assert_selector ".service-star__post", count: 5
    assert_every_title_on_one_line
    eventually("the page should not scroll sideways") { !evaluate_script("document.documentElement.scrollWidth > window.innerWidth") }
  end
end
