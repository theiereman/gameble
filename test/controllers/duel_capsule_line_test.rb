require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/lanes_duels"

# The finished duel's capsule line: the winner reads CAPSULE DE DUEL GAGNÉE linked to the capsule screen, or why there is
# none; the loser reads nothing.
class DuelCapsuleLineTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include LanesDuels

  setup { befriended_with_decks }

  # A live duel past its deadline with Lea gone: her absence gives Hugo the duel.
  def won_by_hugo
    duel = duel_of(:lanes)
    duel.update_columns(move_deadline_at: 5.minutes.ago, started_at: 5.minutes.ago)
    duel.seats.find_by!(role: "challenger").update!(present_until: 5.minutes.ago)
    duel.seats.find_by!(role: "opponent").update!(present_until: 1.minute.from_now)
    assert Game::ForfeitByAbsence.new.call(token: duel.token, turn: duel.awaited_turn).success?
    duel
  end

  def visit_as(player, duel, locale)
    sign_in(player)
    get duel_path(locale:, token: duel.token)
    assert_response :success
  end

  test "the winner reads the granted capsule linked to the capsule screen, in both languages; the loser reads nothing" do
    duel = won_by_hugo

    visit_as(@hugo, duel, :en)
    assert_select ".duel-capsule a[href='#{booster_path(locale: :en)}']", text: "DUEL CAPSULE WON"
    visit_as(@hugo, duel, :fr)
    assert_select ".duel-capsule a", text: "CAPSULE DE DUEL GAGNÉE"
    visit_as(@lea, duel, :en)
    assert_select ".duel-capsule, .duel-capsule-spent", 0
  end

  test "a win after another win that day says so" do
    duel = won_by_hugo
    Game::Duel.where(id: duel.id).update_all(capsule: Game::DuelCapsule::ALREADY_WON_TODAY)

    visit_as(@hugo, duel, :en)
    assert_select ".duel-capsule-spent p.duel-capsule__none", text: "Duel capsule already won today."
  end
end
