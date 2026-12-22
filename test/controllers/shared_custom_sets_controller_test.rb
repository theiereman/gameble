require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/custom_sets"
require_relative "../support/market"
require_relative "../../app/domains/accounts/test/support/player_records"

class SharedCustomSetsControllerTest < ActionDispatch::IntegrationTest
  include SteamSignIn
  include Holdings
  include CustomSets
  include MarketSettings
  include PlayerRecords

  setup do
    @owner = accounts_players(:player)
    @friend = accounts_players(:moderator)
    @custom_set = create_custom_set(@owner, card_ids: %i[portal common_card rare_card].map { catalog_cards(it).id })
    hold(@owner, catalog_card_seasons(:common_card_one).id)
  end

  def show_set! = Game::ShowCustomSet.new.call(player: @owner, token: @custom_set.token).value!

  def album_path(set_token = @custom_set.token) = brother_custom_set_path(locale: :en, token: @owner.token, set_token:)

  def copy! = post(brother_custom_set_copy_path(locale: :en, token: @owner.token, set_token: @custom_set.token))

  def slug(name) = catalog_cards(name).slug

  test "the author shows the set, shares its link and hides it again" do
    sign_in(@owner)
    get custom_set_path(locale: :en, token: @custom_set.token)
    assert_select "form[action=?] button", custom_set_share_path(locale: :en, token: @custom_set.token), "Show on profile"
    assert_select "#share-set-sheet", false

    post custom_set_share_path(locale: :en, token: @custom_set.token)
    assert_redirected_to custom_set_path(locale: :en, token: @custom_set.token)
    follow_redirect!
    assert_select "[data-controller=share] button[data-dialog-opener-dialog-value=share-set-sheet]", "Share"
    assert_select "#share-set-sheet input.share-sheet__url[value$=?]", album_path
    assert_select "#share-set-sheet .share-sheet__note", false

    get library_path(locale: :en)
    assert_select ".custom-sets .set-tile__kind", "Custom set · 3 games · On your profile"

    delete custom_set_share_path(locale: :en, token: @custom_set.token)
    get album_path
    assert_response :not_found
  end

  test "the share sheet says who can open the link when the profile is not public" do
    show_set!
    sign_in(@owner)

    { "friends_only" => "Only your friends can open this link.", "private" => "Your profile is private: only you can open this link." }.each do |visibility, line|
      force_visibility(@owner, visibility)
      get custom_set_path(locale: :en, token: @custom_set.token)

      assert_select "#share-set-sheet .share-sheet__note", line
    end
  end

  test "a refused name is not shown, and another player's set answers as a missing page" do
    show_set!
    Game::RefuseCustomSetName.new.call(staff: @friend, token: @custom_set.token, name: @custom_set.name).value!
    sign_in(@owner)

    post custom_set_share_path(locale: :en, token: @custom_set.token)
    assert_redirected_to custom_set_path(locale: :en, token: @custom_set.token)
    assert_equal "NAME REFUSED · Rename the set to show it on your profile.", flash[:alert]

    sign_in(@friend)
    post custom_set_share_path(locale: :en, token: @custom_set.token)
    assert_response :not_found
    delete custom_set_share_path(locale: :en, token: @custom_set.token)
    assert_response :not_found
  end

  test "a visitor sees a shown set's album with the owner's cards, its actions greyed and no database id" do
    show_set!

    get album_path

    assert_response :success
    assert_select "meta[name=robots][content=noindex]"
    assert_select "h1#set-album-heading", /Mes favoris/
    assert_equal "1/3", css_select(".set-album__count").sole.text.squish
    assert_select ".set-album__actions button[disabled]", "Copy this set"
    assert_select ".set-album__actions .friends__more", false
    assert_select ".collection-slot__new, .goal-control, form[action$='/copy']", false
    query = "?brother=#{@owner.token}&custom_set=#{@custom_set.token}"
    assert_select ".set-album__grid a.card-link[href=?]", "/en/cards/#{slug(:common_card)}/seasons/1#{query}"
    assert_no_match(/custom_set_\d|data-id=|custom-sets\/#{@custom_set.id}\b/, response.body)
  end

  test "a signed-in visitor reports the set's name from the more-actions menu" do
    show_set!
    sign_in(@friend)

    get album_path

    assert_select ".set-album__actions .friends__menu button[data-dialog-opener-dialog-value=custom-set-report-dialog]", "REPORT"
    assert_select "dialog#custom-set-report-dialog"
  end

  test "a private, library or unknown set answers as a missing page" do
    library = create_library_set(@owner)

    [ @custom_set.token, library.token, "1" * 24 ].each do |token|
      get album_path(token)

      assert_response :not_found, token
    end
  end

  test "a profile the viewer cannot see hides its shown sets" do
    show_set!

    [ [ "friends_only", nil ], [ "private", nil ], [ "public", Time.current ] ].each do |visibility, banned_at|
      force_visibility(@owner, visibility, banned_at:)
      get album_path

      assert_response :not_found
      assert_select ".profile-unavailable"
    end
    force_visibility(@owner, "public")
    @owner.update_columns(banned_at: nil, deleted_at: Time.current, steam_id: nil)
    get album_path
    assert_response :not_found
  end

  test "a shown set is on the profile, and the section is absent when none is shown" do
    get brother_path(locale: :en, token: @owner.token)
    assert_select "#profile-custom-sets-heading", false

    show_set!
    get brother_path(locale: :en, token: @owner.token)

    assert_select "section[aria-labelledby=profile-custom-sets-heading] a.set-tile[href=?]", album_path
  end

  test "a card opened from a shown set browses that set and leads back to its album" do
    show_set!
    sign_in(@friend)

    get card_season_path(locale: :en, slug: slug(:common_card), number: 1, custom_set: @custom_set.token, brother: @owner.token)

    assert_response :success
    assert_select "a[href=?]", album_path
    %i[portal rare_card].each do |neighbour|
      assert_select "a[href^=?][href*=?]", "/en/cards/#{slug(neighbour)}/", "brother=#{@owner.token}&custom_set=#{@custom_set.token}"
    end
  end

  test "copying opens the copier's own album" do
    show_set!
    sign_in(@friend)
    get album_path
    assert_select ".set-album__actions form[action=?]", brother_custom_set_copy_path(locale: :en, token: @owner.token, set_token: @custom_set.token)

    copy!

    assert_redirected_to custom_set_path(locale: :en, token: latest_custom_set.token)
    assert_equal @friend.id, latest_custom_set.player_id

    get album_path
    assert_select ".set-album__actions form[action$='/copy']", false
    assert_select ".set-album__actions a[href=?]", custom_set_path(locale: :en, token: latest_custom_set.token), "See my set"
    copy!
    assert_redirected_to album_path
    assert_equal "ALREADY COPIED · This set is already one of yours.", flash[:alert]
  end

  test "a shown copy names its first author, anonymous once their profile is out of the viewer's sight" do
    show_set!
    copied = Game::CopyCustomSet.new.call(player: @friend, token: @custom_set.token).value!
    Game::ShowCustomSet.new.call(player: @friend, token: copied.token).value!
    copy_path = brother_custom_set_path(locale: :en, token: @friend.token, set_token: copied.token)
    name = "Ariadne"
    @owner.update_columns(persona_name: name)

    get copy_path
    assert_select ".set-album__credit", "Original author: #{name}"
    assert_select ".set-album__credit a[href=?]", brother_path(locale: :en, token: @owner.token)
    get brother_path(locale: :en, token: @friend.token)
    assert_select "section[aria-labelledby=profile-custom-sets-heading] .set-tile__kind", /Original author: #{name}/
    get album_path
    assert_select ".set-album__credit", false

    [ [ "private", nil ], [ "public", Time.current ] ].each do |visibility, banned_at|
      force_visibility(@owner, visibility, banned_at:)
      get copy_path
      assert_select ".set-album__credit", "Original author: anonymous"
      assert_select ".set-album__credit a", false
    end
  end

  test "with every slot taken, copy leads to the slot purchase and a posted copy is refused" do
    show_set!
    open_market!
    5.times { create_custom_set(@friend, name: "Set #{it}") }
    sign_in(@friend)

    get album_path
    assert_select ".set-album__actions a[href=?][data-action='purchase-dialog#open']", new_slot_purchase_path(locale: :en, capacity: "custom-sets", slot: 6)
    assert_select "#slot-purchase-dialog"

    copy!
    assert_redirected_to album_path
    assert_match(/10 SETS AT MOST/, flash[:alert])
  end

  test "a copy of a hidden set answers as a missing page" do
    sign_in(@friend)

    copy!

    assert_response :not_found
  end

  test "reporting a shown set's name files it for staff, who keep or refuse it from their queue" do
    show_set!
    sign_in(accounts_players(:administrator))
    post brother_custom_set_report_path(locale: :en, token: @owner.token, set_token: @custom_set.token)
    assert_redirected_to album_path

    sign_in(@friend)
    get staff_queue_path(locale: :en), headers: { "Turbo-Frame" => "staff-queue-items" }
    assert_select "#staff-queue-row-#{@custom_set.token}" do
      assert_select ".staff-queue__kind", "Set name reported"
      assert_select ".staff-queue__text", "Mes favoris"
      assert_select "form[action=?]", staff_queue_set_name_keep_path(locale: :en, token: @custom_set.token)
    end
    get back_office_reports_path(locale: :en)
    assert_select "td[data-report-subject]", "Set name: Mes favoris"

    stream = { "Accept" => "text/vnd.turbo-stream.html" }
    post staff_queue_set_name_decline_path(locale: :en, token: @custom_set.token), params: { name: "Old" }, headers: stream
    assert_select "turbo-stream[action=replace][target=?]", "staff-queue-row-#{@custom_set.token}"

    post staff_queue_set_name_decline_path(locale: :en, token: @custom_set.token), params: { name: "Mes favoris" }, headers: stream
    assert_response :success
    get album_path
    assert_response :not_found
    assert_equal 0, Accounts::PendingReports.size
  end

  test "a player may not decide a reported set name" do
    show_set!
    sign_in(@owner)

    post staff_queue_set_name_keep_path(locale: :en, token: @custom_set.token), params: { name: "Mes favoris" }

    assert_response :forbidden
  end
end
