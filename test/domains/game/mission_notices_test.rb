require "test_helper"
require_relative "../../support/game_packs"
require_relative "../../../app/domains/accounts/test/support/player_records"
require_relative "../../../app/domains/game/test/support/game_trades"
require_relative "../../../app/domains/game/test/support/mission_records"

# A finished mission reaches the player's open screens: one notice each, in their language, and the hub told to refresh.
class Game::MissionNoticesTest < ActiveSupport::TestCase
  include ActionCable::TestHelper
  include ActiveJob::TestHelper
  include GamePacks
  include GameTrades
  include MissionRecords
  include PlayerRecords

  setup do
    @player = accounts_players(:player)
    @friend = accounts_players(:moderator)
  end

  def open_on(day)
    @day = day
    travel_to(day.in_time_zone("UTC") + 15.hours)
  end

  def deliver(&) = record_missions(and_run: PlayerStreamJob, &)
  def messages(player, locale) = broadcasts(PlayerStream.name(player, locale)).map { Nokogiri::HTML5.fragment(ActiveSupport::JSON.decode(it)) }

  def mission_toasts(player, locale)
    title = I18n.t("missions.completed.title", locale:)
    messages(player, locale).flat_map { it.css("turbo-stream[action=append][target=toasts] template").to_a }
      .map { Nokogiri::HTML5.fragment(it.inner_html).at_css(".toast") }
      .select { it.at_css(".toast__title")&.text == title }
  end

  def announced(player, locale) = mission_toasts(player, locale).map { it.at_css(".toast__message").text }

  def open_the_twentieth_capsule
    open_capsules!(@player, 19, on: @day)
    create_pack(@player)
    Game::OpenPack.new.call(player: @player).value!
  end

  test "the twentieth capsule announces its mission in each language, held until the last card is revealed" do
    open_on(mission_day("capsules"))
    deliver { open_the_twentieth_capsule }

    { fr: [ "Mission accomplie", "Ouvrir 20 capsules" ], en: [ "Mission accomplished", "Open 20 capsules" ] }.each do |locale, words|
      toast = mission_toasts(@player, locale).sole
      assert_equal words, [ toast.at_css(".toast__title").text, toast.at_css(".toast__message").text ]
      assert toast.key?("data-toast-after-reveal"), "a finished mission waits for the opening's reveal"
    end
    assert_no_broadcasts PlayerStream.name(@friend, :fr)
  end

  test "the recording job run twice announces the mission once, and tells the hub to refresh" do
    open_on(mission_day("capsules"))
    open_capsules!(@player, 20, on: @day)

    deliver { 2.times { record_mission(@player, "capsules") } }

    assert_equal [ "Ouvrir 20 capsules" ], announced(@player, :fr)
    assert_equal [ "bank-updated" ], messages(@player, :fr).flat_map { it.css("turbo-stream[action=gameble-event]").map { |signal| signal["event"] } }
  end

  test "a trade that finishes the day's and the week's missions announces each by its name, and one of them for the friend" do
    open_on(first_mission_day(MissionRecords::SEARCHED_FROM) { |date| !date.monday? && (%w[trade weekly_friends] - running_mission_keys_on(date)).empty? })
    2.times { |number| trade!(@player, stranger(number), offered: 1, requested: 1, closed_at: 1.day.ago) }

    deliver do
      conclude_trade(@player, @friend, offer: { catalog_card_seasons(:common_card_one).id => 1 }, request: { catalog_card_seasons(:uncommon_card_one).id => 1 })
    end

    assert_equal [ "Faire un échange", "Échanger avec 3 amis" ], announced(@player, :fr)
    assert_equal [ "Faire un échange" ], announced(@friend, :fr)
  end

  test "a mission collected before its notice left is not announced" do
    open_on(mission_day("capsules"))
    record_missions { open_the_twentieth_capsule }
    Game::Missions::CollectCapsule.new.call(player: @player, mission: "capsules", period_start: @day).value!

    perform_enqueued_jobs(only: PlayerStreamJob)

    assert_empty announced(@player, :fr)
  end
end
