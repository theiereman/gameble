require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/shooting_duels"
require_relative "../support/live_duels"

# The finished duel's capsule line: the winner reads CAPSULE DE DUEL GAGNÉE linked to the capsule screen, or why there is
# none; the loser reads nothing.
class DuelCapsuleLineTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include ShootingDuels
  include LiveDuels

  setup do
    @lea = accounts_players(:player)
    @hugo = accounts_players(:moderator)
    shooting_deck(@lea)
    shooting_deck(@hugo)
    add_a_card_of_each_other_tier(Catalog::PublishedSeason.call)
  end

  def won_by_hugo
    duel = start_practice(@lea)
    duel.update!(mode: "live", move_deadline_at: 5.minutes.ago, started_at: 5.minutes.ago, shooter: "challenger", first_caller: "challenger")
    duel.seats.find_by!(role: "challenger").update!(mode: "live")
    duel.seats.find_by!(role: "opponent").update!(player_id: @hugo.id, mode: "live")
    assert Game::ForfeitByAbsence.new.call(token: duel.token, move_number: duel.move_number).success?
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
    assert_select "#duel-capsule-line .duel-capsule a[href='#{booster_path(locale: :en)}']", text: "DUEL CAPSULE WON"
    visit_as(@hugo, duel, :fr)
    assert_select "#duel-capsule-line .duel-capsule a", text: "CAPSULE DE DUEL GAGNÉE"
    visit_as(@lea, duel, :en)
    assert_select "#duel-capsule-line *", 0
  end

  test "a win after another win that day says so" do
    duel = won_by_hugo
    Game::Duel.where(id: duel.id).update_all(capsule: Game::DuelCapsule::ALREADY_WON_TODAY)

    visit_as(@hugo, duel, :en)
    assert_select "#duel-capsule-line p.duel-capsule__none", text: "Duel capsule already won today."
  end
end
