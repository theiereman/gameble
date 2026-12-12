require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../../app/domains/game/test/support/shooting_duels"

# The data export lists a finished shooting duel with every shot and stake, the opponent unnamed.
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
    @duel = record_shot(as_shooting(accepted))
  end

  def export(player) = PlayerExport.new(Accounts::Player.find(player.id), locale: :en).to_h

  test "a finished duel lists every shot from the player's side and the stakes, the opponent unnamed" do
    @duel.stakes.create!(side: "challenger", card_season_id: Catalog::CardSeason.pick(:id), quantity: 1)
    @duel.update!(state: "finished", result: "challenger", ending: "ko", ended_at: Time.current)

    mine = export(@lea)
    theirs = export(@hugo)
    duel = mine[:duels].sole

    assert_equal [], mine[:ongoingDuels]
    assert_equal [ 2, "deferred", "ko" ], duel.values_at(:rulesVersion, :mode, :ending)
    assert_equal [ true ], duel[:shots].map { it[:byYou] }
    assert_equal %i[number byYou passed card target attack defence seum roll hit damage riposte yourLife opponentLife], duel[:shots].first.keys
    assert_equal [ true ], duel[:stakes].map { it[:byYou] }
    assert_equal [ false ], theirs[:duels].sole[:stakes].map { it[:byYou] }
    assert_equal [ false ], theirs[:duels].sole[:shots].map { it[:byYou] }
    [ "Hugo", @hugo.token, @duel.token ].each { assert_not_includes mine.to_json, it }
  end
end
