require "test_helper"
require_relative "../../app/domains/game/test/support/friendships"
require_relative "../../app/domains/game/test/support/game_trades"

# A message reaches both players' private streams once its transaction has committed.
class PlayerStreamMessageTest < ActiveSupport::TestCase
  include ActionCable::TestHelper
  include ActiveJob::TestHelper
  include Friendships
  include GameTrades

  setup do
    @hugo = accounts_players(:player)
    @lea = accounts_players(:moderator)
    @hugo.update!(persona_name: "Hugo")
    @lea.update!(persona_name: "Léa")
    make_friends(@hugo, @lea)
    @trade = create_trade_row!(@hugo, @lea, status: "open", proposed_at: Time.current, expires_at: 7.days.from_now)
  end

  def received(player, locale = :en)
    Nokogiri::HTML5.fragment(ActiveSupport::JSON.decode(broadcasts(PlayerStream.name(player, locale)).sole))
  end

  test "the message is appended for both players by a job, and only the other one hears it announced" do
    assert_enqueued_with(job: PlayerStreamJob) do
      Game::Conversations::PostMessage.new.call(player: @hugo, trade_token: @trade.token, body: "Still free?").value!
    end
    perform_enqueued_jobs(only: PlayerStreamJob)

    token = @trade.token
    [ @hugo, @lea ].each do |player|
      stream = received(player)
      row = stream.css("turbo-stream[action=append][target='thread-messages-#{token}'] template li").sole
      assert_equal "Still free?", row.at_css(".trade-thread__body").text
      assert_equal "Hugo", row.at_css(".trade-thread__author").text
      assert_equal "1", stream.at_css("turbo-stream[action=update][target='thread-count-#{token}'] template").text
    end
    assert_empty received(@hugo).css("turbo-stream[target='thread-announcements-#{token}']")
    assert_equal "Hugo: Still free?", received(@lea).at_css("turbo-stream[action=append][target='thread-announcements-#{token}'] template p").text
    assert_equal "Hugo : Still free?", received(@lea, :fr).at_css("turbo-stream[target='thread-announcements-#{token}'] template p").text
  end

  test "nothing is broadcast by a message the transaction rolled back" do
    assert_no_enqueued_jobs(only: PlayerStreamJob) do
      Game::Conversations::PostMessage.new.call(player: @hugo, trade_token: @trade.token, body: "a" * 1001)
    end
  end

  test "a long message is cut at about a hundred characters in the announcement" do
    Game::Conversations::PostMessage.new.call(player: @hugo, trade_token: @trade.token, body: "x" * 300).value!
    perform_enqueued_jobs(only: PlayerStreamJob)

    text = received(@lea).at_css("turbo-stream[target='thread-announcements-#{@trade.token}'] template p").text
    assert_operator text.length, :<=, 110
    assert text.end_with?("…")
  end
end
