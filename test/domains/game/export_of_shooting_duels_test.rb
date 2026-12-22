require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../../app/domains/game/test/support/shooting_duels"

# The data export lists a finished version-2 duel with its row and stakes, the opponent unnamed.
class Game::ExportOfShootingDuelsTest < ActiveSupport::TestCase
  include LiveDuels
  include ShootingDuels

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @hugo.update!(persona_name: "Hugo")
    deck_of(@lea, name: "Lea deck")
    deck_of(@hugo, name: "Hugo deck")
    befriend_online(@lea, @hugo)
    Accounts::Presence.where(player_id: @hugo.id).delete_all
    challenge = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days: 2).value!
    accepted = Game::AcceptChallenge.new.call(player: @hugo, token: challenge.token, move_number: challenge.move_number).value!
    @duel = finish_shooting(as_shooting(accepted))
  end

  def export(player) = PlayerExport.new(Accounts::Player.find(player.id), locale: :en).to_h

  test "a finished duel lists its row and its stakes from the player's side, with no shot and the opponent unnamed" do
    @duel.stakes.create!(side: "challenger", card_season_id: Catalog::CardSeason.pick(:id), quantity: 1)

    mine = export(@lea)
    theirs = export(@hugo)
    duel = mine[:duels].sole

    assert_equal [], mine[:ongoingDuels]
    assert_equal [ 2, "deferred", "ko", "win" ], duel.values_at(:rulesVersion, :mode, :ending, :result)
    assert_not duel.key?(:shots)
    assert_equal [ true ], duel[:stakes].map { it[:byYou] }
    assert_equal [ false ], theirs[:duels].sole[:stakes].map { it[:byYou] }
    [ "Hugo", @hugo.token, @duel.token ].each { assert_not_includes mine.to_json, it }
  end
end
