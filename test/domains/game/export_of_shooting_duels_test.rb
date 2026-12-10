require "test_helper"
require_relative "../../support/live_duels"
require_relative "../../support/shooting_duels"

# The data export lists a finished shooting duel with every shot and stake, the opponent unnamed, and a duel in progress as the
# player's own view of it.
class Game::ExportOfShootingDuelsTest < ActiveSupport::TestCase
  include LiveDuels
  include ShootingDuels

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    @hugo.update!(persona_name: "Hugo")
    shooting_deck(@lea, name: "Lea deck")
    shooting_deck(@hugo, name: "Hugo deck")
    befriend_online(@lea, @hugo)
    Accounts::Presence.where(player_id: @hugo.id).delete_all
    challenge = Game::ChallengeFriend.new.call(player: @lea, friend_token: @hugo.token, days: 2).value!
    @duel = Game::AcceptChallenge.new.call(player: @hugo, token: challenge.token, move_number: challenge.move_number, first: :challenger).value!
    shoot(@lea, @duel, card: 0, target: 0)
  end

  def export(player) = PlayerExport.new(Accounts::Player.find(player.id), locale: :en).to_h

  test "a duel in progress is the player's own view: the opponent's queue order is nowhere, and it is not among the finished duels" do
    mine = export(@lea)

    assert_equal [], mine[:duels]
    duel = mine[:ongoingDuels].sole
    assert_equal [], duel[:opponent][:queue]
    assert_operator duel[:opponent][:hand].size + duel[:opponent][:waiting], :<=, 8
    assert_operator duel[:you][:hand].size + duel[:you][:queue].size, :>, 0
    assert_equal [ true ], duel[:journal].map { it[:byYou] }
    assert_not_includes mine.to_json, @duel.token
    assert_not_includes mine.to_json, "Hugo"
  end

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
