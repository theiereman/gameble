require "test_helper"
require_relative "../support/card_window_requests"
require_relative "../support/steam_sign_in"
require_relative "../support/holdings"
require_relative "../support/custom_sets"
require_relative "../../app/domains/accounts/test/support/player_records"

class SharedCustomSetsControllerTest < ActionDispatch::IntegrationTest
  include CardWindowRequests
  include SteamSignIn
  include Holdings
  include CustomSets
  include PlayerRecords

  setup do
    @owner = accounts_players(:player)
    @friend = accounts_players(:moderator)
    @custom_set = create_custom_set(@owner, card_ids: %i[portal common_card rare_card].map { catalog_cards(it).id })
    hold(@owner, catalog_card_seasons(:common_card_one).id)
  end

  def show_set! = Game::ShowCustomSet.new.call(player: @owner, token: @custom_set.token).value!

  def album_path(set_token = @custom_set.token) = brother_custom_set_path(locale: :en, token: @owner.token, set_token:)

  def author_album_path = brother_author_custom_set_path(locale: :en, token: @owner.token, set_token: @custom_set.token)

  def follow_path = brother_custom_set_follow_path(locale: :en, token: @owner.token, set_token: @custom_set.token)

  def slug(name) = catalog_cards(name).slug

  test "the author shows the set, shares its link and hides it again" do
    sign_in(@owner)
    get custom_set_path(locale: :en, token: @custom_set.token)
    assert_select "form[action=?] button", custom_set_share_path(locale: :en, token: @custom_set.token), "Publish"
    assert_select "#share-set-sheet", false

    post custom_set_share_path(locale: :en, token: @custom_set.token)
    assert_redirected_to custom_set_path(locale: :en, token: @custom_set.token)
    follow_redirect!
    assert_select "[data-controller=share] button[data-dialog-opener-dialog-value=share-set-sheet]", "Share"
    assert_equal [ "Edit", "Make private", "Delete" ], css_select(".set-album__phone-menu .friends__menu-item").map { it.text.squish }
    assert_equal [ "Edit", "Make private", "Delete" ], css_select(".set-album__wide-action").map { it.text.squish }
    assert_select ".set-album__credit", "Public · No followers"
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
    assert_select ".set-album__actions button[disabled]", "Follow"
    assert_select ".set-album__actions .friends__more", false
    assert_select ".collection-slot__new, .goal-control, form[action$='/follow']", false
    query = "?brother=#{@owner.token}&custom_set=#{@custom_set.token}"
    assert_select ".set-album__grid a.card-link[href=?]", "/en/cards/#{slug(:common_card)}/seasons/1#{query}"
    assert_no_match(/custom_set_\d|data-id=|custom-sets\/#{@custom_set.id}\b/, response.body)
  end

  test "a signed-in visitor reports the set's name from the more-actions menu" do
    show_set!
    sign_in(@friend)

    get album_path

    assert_select ".set-album__actions .friends__menu button[data-dialog-opener-dialog-value=custom-set-report-dialog]", "Report"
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

    assert_select "section[aria-labelledby=profile-custom-sets-heading] a.set-tile[href=?]", author_album_path
  end

  test "a card opened from a shown set browses that set and leads back to its album" do
    show_set!
    sign_in(@friend)

    get_card_window card_season_path(locale: :en, slug: slug(:common_card), number: 1, custom_set: @custom_set.token, brother: @owner.token)

    assert_response :success
    assert_equal album_path, screen_behind
    %i[portal rare_card].each do |neighbour|
      assert_select "a[href^=?][href*=?]", "/en/cards/#{slug(neighbour)}/", "brother=#{@owner.token}&custom_set=#{@custom_set.token}"
    end
  end

  test "following a set from its album keeps the reader there, with the goal and unfollow buttons and the viewer's own cards" do
    show_set!
    sign_in(@friend)
    get album_path
    assert_equal "0/3", css_select(".set-album__count").sole.text.squish
    assert_select ".set-album__credit", /\ABy .+ · No followers\z/
    assert_select ".set-album__credit a[href=?]", brother_path(locale: :en, token: @owner.token)
    assert_select ".set-album__actions form[action=?] button.button--icon[data-tip=Follow]", follow_path, "Follow"
    assert_select ".set-album__actions.keypad", 0
    assert_select ".goal-control", false

    post follow_path
    assert_redirected_to album_path
    follow_redirect!
    assert_select ".set-album__credit", /1 follower\z/
    assert_select ".goal-control button.button--icon[data-tip='Mark as goal']", "Mark as goal"
    assert_select "form[action=?] input[name=_method][value=delete]", follow_path
    assert_select "button[data-tip=Unfollow]", "Unfollow"
    assert_select ".set-album__actions.keypad", 1

    post library_goals_path(locale: :en), params: { custom_set: @custom_set.token }
    assert_redirected_to album_path
    follow_redirect!
    assert_select ".goal-control--set button[data-tip='Remove from goals']"
    get library_path(locale: :en)
    assert_select "#goals a.goal-row[href=?]", album_path

    delete follow_path
    assert_redirected_to album_path
    assert_empty Game::GoalNeeds.call(@friend)
  end

  test "opened from the profile, the album shows its author's cards, through its cards and its follow button" do
    show_set!
    sign_in(@friend)
    get author_album_path
    assert_equal "1/3", css_select(".set-album__count").sole.text.squish
    assert_select ".collection-slot__new", false
    card_path = css_select(".set-album__grid a.card-link").map { it["href"] }.find { it.include?(slug(:common_card)) }

    get_card_window card_path
    assert_equal author_album_path, screen_behind
    assert_select "a[href*='custom_set='][href*='cards_of=author']"

    post follow_path, params: { cards_of: "author" }
    assert_redirected_to author_album_path
    follow_redirect!
    assert_equal "1/3", css_select(".set-album__count").sole.text.squish
    assert_select ".goal-control button[data-tip='Mark as goal']"
    assert_select "input[name=cards_of][value=author]"
  end

  test "a hidden set is not followed, and past the limit the refusal is said on the album" do
    sign_in(@friend)
    post follow_path
    assert_response :not_found

    show_set!
    insert_followed_sets(@owner, @friend, 50)
    post follow_path
    assert_redirected_to album_path
    assert_match(/\A50 FOLLOWED SETS AT MOST/, flash[:alert])
  end

  test "the collection counts the followed sets, shows the latest four and leads to the players' sets" do
    sign_in(@friend)
    get library_path(locale: :en)
    assert_select ".followed-sets .custom-sets__note", "0 / 50"
    assert_select ".followed-sets a[href=?]", player_sets_path(locale: :en), "Players' sets"
    assert_select ".followed-sets .set-tile", false

    insert_followed_sets(@owner, @friend, 5)
    get library_path(locale: :en)
    assert_select ".followed-sets .custom-sets__note", "5 / 50"
    assert_select ".followed-sets a.set-tile", 4
    assert_select ".followed-sets a[href=?]", player_sets_path(locale: :en, followed: 1), "See all"
  end

  test "the players' sets are searched, filtered and sorted from the address, and page by page" do
    show_set!
    sign_in(@friend)
    insert_followed_sets(@owner, @friend, 25)

    get player_sets_path(locale: :en)
    assert_select "#player-sets-tiles a.set-tile", 24
    assert_select "#collection-results-status", "26 sets"
    get player_sets_path(locale: :en, page: 2), headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_select "turbo-stream[action=append][target=player-sets-tiles] a.set-tile", 2

    get player_sets_path(locale: :en, q: "favoris")
    assert_select "#player-sets-tiles a.set-tile[href=?]", album_path, 1
    assert_select "#player-sets-tiles .set-tile__kind", /\ABy /
    get player_sets_path(locale: :en, followed: 1, sort: "newest")
    assert_select "#collection-results-status", "25 sets"
    assert_select "input[name=followed][checked]"
    assert_select "input[type=hidden][name=sort][value=newest]"
    assert_no_match(/custom_set_\d|custom-sets\/#{@custom_set.id}\b/, response.body)

    get player_sets_path(locale: :en, q: "nothing like it", sort: "bogus")
    assert_response :success
    assert_select "#player-sets-tiles", false
  end

  test "one's own public set is listed too, and opens one's own album" do
    show_set!
    sign_in(@owner)

    get player_sets_path(locale: :en)

    assert_select "#player-sets-tiles a.set-tile[href=?]", custom_set_path(locale: :en, token: @custom_set.token)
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
