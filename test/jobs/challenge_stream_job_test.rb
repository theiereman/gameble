require "test_helper"
require_relative "../support/live_duels"
require_relative "../../app/domains/game/test/support/shooting_duels"

# What a challenge pushes on each player's private stream: the dialog for the friend, the board for the challenger once
# accepted, and nothing at all to the challenger when the friend refuses.
class ChallengeStreamJobTest < ActiveSupport::TestCase
  include ActionCable::TestHelper
  include LiveDuels
  include ShootingDuels

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    deck_of(@lea, name: "Lea secret deck")
    deck_of(@hugo)
    befriend_online(@lea, @hugo)
    @duel = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token).value!
  end

  def notices_of(type) = PlayerStream.notices(Rails.configuration.event_store.read.of_type([ type ]).last)

  def pushed(player, locale = :en)
    messages = broadcasts(PlayerStream.name(player, locale))
    Nokogiri::HTML5.fragment(messages.map { ActiveSupport::JSON.decode(it) }.join)
  end

  def dialog_in(fragment) = Nokogiri::HTML5.fragment(fragment.at_css("turbo-stream[target='challenge-received'] template").inner_html)

  test "the friend's stream gets the dialog with the challenger's cards in both locales, and the challenger's gets none" do
    PlayerStreamJob.perform_now(notices_of(Game::DuelChallengeSent))

    %i[en fr].each do |locale|
      dialog = dialog_in(pushed(@hugo, locale))
      assert_equal 8, dialog.css(".duel-challenge__card").size
      assert_equal I18n.t("duels.challenge.received.title", locale:), dialog.at_css(".duel-offer__title").text
      assert_not_includes dialog.to_html, "Lea secret deck"
      assert_empty pushed(@lea, locale).css("turbo-stream[target='challenge-received']")
    end
  end

  test "the friend's dialog comes before the signal that refreshes the Duels screen, so the screen waits under the open dialog" do
    PlayerStreamJob.perform_now(notices_of(Game::DuelChallengeSent))

    actions = pushed(@hugo).css("turbo-stream").map { it["target"] || it["event"] }

    assert_operator actions.index("challenge-received"), :<, actions.index("duels-updated")
  end

  test "a cancellation empties the friend's dialog" do
    Game::CancelChallenge.new.call(player: @lea, token: @duel.token, move_number: 0).value!

    PlayerStreamJob.perform_now(notices_of(Game::DuelChallengeCancelled))

    assert_empty dialog_in(pushed(@hugo)).css("dialog")
  end

  test "an acceptance sends the challenger to the board and closes the friend's dialog" do
    Game::AcceptChallenge.new.call(player: @hugo, token: @duel.token, move_number: 0).value!

    PlayerStreamJob.perform_now(notices_of(Game::DuelChallengeAccepted))

    assert_equal [ "/en/duels/#{@duel.token}" ], pushed(@lea).css("turbo-stream[action='gameble-visit']").map { it["location"] }
    assert_empty pushed(@hugo).css("turbo-stream[action='gameble-visit']")
    assert_empty dialog_in(pushed(@hugo)).css("dialog")
  end

  test "a refusal pushes nothing to the challenger" do
    Game::RefuseChallenge.new.call(player: @hugo, token: @duel.token, move_number: 0).value!

    PlayerStreamJob.perform_now(notices_of(Game::DuelChallengeRefused))

    assert_empty broadcasts(PlayerStream.name(@lea, :en))
    assert_empty dialog_in(pushed(@hugo)).css("dialog")
  end

  test "the seat streams render both boards once accepted" do
    Game::AcceptChallenge.new.call(player: @hugo, token: @duel.token, move_number: 0).value!

    DuelStreamJob.perform_now(@duel.id)

    %w[challenger opponent].each { assert_equal 1, ActionCable.server.pubsub.broadcasts(DuelStream.name(seat_of(@duel, it).stream_key, :en)).size }
  end
end
