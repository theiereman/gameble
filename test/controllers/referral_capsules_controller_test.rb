require "test_helper"
require_relative "../support/counting_rate_limit"
require_relative "../support/game_packs"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/referral_records"

class ReferralCapsulesControllerTest < ActionDispatch::IntegrationTest
  include CountingRateLimit
  include GamePacks
  include ReferralRecords
  include SteamSignIn

  BUTTON = ".invite-panel__referral .referral-slots form".freeze
  LINE = "li#bell-referral-capsules".freeze

  setup do
    @player = accounts_players(:player)
    @newcomer = accounts_players(:moderator)
    @newcomer.update!(persona_name: "Nova")
    sign_in(@player)
  end

  def waiting_capsule(referee: @newcomer) = waiting_referral!(@player, referee:)

  def get_bell = get(bell_path(locale: :fr), headers: { "Turbo-Frame" => "bell-items" })

  def assert_bell_sentence(sentence)
    get_bell
    assert_select "#{LINE}[data-bell-lasting=true] a[href='/fr/friends#friends-referral']" do
      assert_select ".bell__sentence", sentence
      assert_select ".bell__action", "Récupérer"
    end
  end

  test "the button is under the gauge only while a capsule waits" do
    get friends_path(locale: :fr)
    assert_select BUTTON, 0

    waiting_capsule
    get friends_path(locale: :fr)
    assert_select "#{BUTTON}[action='/fr/friends/referral-capsules'][method=post] button", "Récupérer la capsule"

    waiting_capsule(referee: nil)
    get friends_path(locale: :en)
    assert_select "#{BUTTON} button", "Collect the capsules"
  end

  test "the bell names the newcomer for one capsule, not once they are gone, and counts several" do
    referral = waiting_capsule
    assert_bell_sentence "Nova a ouvert sa première capsule. Une capsule de parrainage vous attend."

    referral.update!(referee_id: nil)
    assert_bell_sentence "Une capsule de parrainage vous attend."

    waiting_capsule
    assert_bell_sentence "2 capsules de parrainage vous attendent."
  end

  test "a collection leads back to the Friends screen with no toast, and the button and the bell line are gone" do
    2.times { waiting_capsule(referee: nil) }
    get friends_path(locale: :fr)

    post referral_capsules_path(locale: :fr)

    assert_redirected_to friends_path(locale: :fr)
    assert_empty flash
    assert_equal 2, pack_count(@player)
    follow_redirect!
    assert_select BUTTON, 0
    get_bell
    assert_select LINE, 0
  end

  test "a collection in place takes away the button and the bell line, brings the reserve's count up to date and shows no toast" do
    waiting_capsule

    post referral_capsules_path(locale: :fr), as: :turbo_stream

    assert_select "turbo-stream[action=replace][target=friends-referral]" do
      assert_select ".referral-slots"
      assert_select "form", 0
    end
    assert_select "turbo-stream[action=remove][target=bell-referral-capsules]"
    assert_select "turbo-stream[action=replace][target=packs-chip]"
    assert_select "turbo-stream[target=toasts]", 0
  end

  test "a collection refused in place says why and keeps the button and the bell line" do
    waiting_capsule
    catalog_seasons(:one).update_columns(status: "draft", published_at: nil)

    post referral_capsules_path(locale: :fr), as: :turbo_stream

    assert_select "turbo-stream[target=friends-referral] form button"
    assert_select "turbo-stream[action=remove]", 0
    assert_select "turbo-stream[target=toasts]", /Aucune saison de cartes/
  end

  test "a second press is refused with a message" do
    waiting_capsule
    post referral_capsules_path(locale: :fr)

    post referral_capsules_path(locale: :fr)

    assert_redirected_to friends_path(locale: :fr)
    assert_equal "Aucune capsule de parrainage ne vous attend.", flash[:alert]
  end

  test "with no season published the collection is refused with a message and the button stays" do
    waiting_capsule
    catalog_seasons(:one).update_columns(status: "draft", published_at: nil)

    post referral_capsules_path(locale: :en)

    assert_equal "No card season is open. Come back later for your referral capsule.", flash[:alert]
    follow_redirect!
    assert_select "#{BUTTON} button"
  end

  test "more than 5 collections a minute by one player are sent back with their own message" do
    with_counting_rate_limit(ReferralCapsulesController) do
      6.times { post referral_capsules_path(locale: :en) }
    end

    assert_redirected_to friends_path(locale: :en)
    assert_equal "Too many attempts in a minute. Try again in a moment.", flash[:alert]
  end
end
