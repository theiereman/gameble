require "test_helper"
require_relative "../../support/steam_sign_in"
require_relative "../../support/holdings"
require_relative "../../support/market"
require_relative "../../support/market_listings"
require_relative "../../support/market_auctions"
require_relative "../../support/market_bidding"
require_relative "../../support/counting_rate_limit"
require_relative "../../../app/domains/market/test/support/market_records"

class Market::BidsControllerTest < ActionDispatch::IntegrationTest
  include MarketRecords
  include CountingRateLimit
  include Holdings
  include MarketAuctions
  include MarketBidding
  include MarketListings
  include MarketSettings
  include SteamSignIn

  setup do
    @seller = accounts_players(:player)
    @first = accounts_players(:moderator)
    @second = accounts_players(:administrator)
    @card = catalog_card_seasons(:common_card_one)
    open_market!(first_opened_at: 1.day.ago, increment_basis_points: 500, soft_close_seconds: 180)
    hold(@seller, @card.id, 1, reserved: 1)
    @listing = listing!(seller: @seller, card_season: @card, starting_price: 200, ends_at: 1.day.from_now)
    [ @first, @second ].each { fund!(it, 1_000) }
  end

  def post_bid(maximum, locale: :en, token: @listing.token, **extra)
    post market_listing_bids_path(locale:, token:), params: { maximum:, drawn_minimum: "200", **extra }, as: :turbo_stream
  end

  def region = css_select("turbo-stream[action=replace][target=annonce-bid]")

  def answer_title = css_select("#annonce-answer-heading").first&.text

  def refusal = css_select("p#annonce-error, p.market-bid__refusal").first&.text

  test "a visitor is sent home and nothing is placed" do
    assert_no_difference -> { bid_count } do
      post_bid("300")
    end

    assert_redirected_to home_path(locale: :en)
  end

  test "a banned bidder is sent home" do
    sign_in(@second)
    @second.update_columns(banned_at: Time.current)

    assert_no_difference -> { bid_count } do
      post_bid("300")
    end

    assert_redirected_to home_path(locale: :en)
  end

  test "the seller's forged post is refused inline, with no form" do
    sign_in(@seller)
    post_bid("300")

    assert_response :unprocessable_content
    assert_equal "You cannot bid on your own listing.", refusal
    assert_select "turbo-stream[target=annonce-bid] form", false
  end

  test "an unknown token is a 404" do
    sign_in(@second)
    post_bid("300", token: "A" * 24)

    assert_response :not_found
  end

  test "a first bid answers that the bidder leads, focuses the heading and redraws the raising form" do
    sign_in(@second)
    post_bid("300")

    assert_response :success
    assert_equal 1, region.size
    assert_equal "YOU ARE LEADING", answer_title
    assert_select "#annonce-bid[data-focus=heading]"
    assert_select "#annonce-answer .market-answer__body", /Current price/
    assert_select "#annonce-answer .picoin-amount__figure", text: "200"
    assert_select "#annonce-answer .picoin-amount__figure", text: "300"
    assert_select "#annonce-minimum", /More than your current maximum, 300/
    assert_select "input#annonce-maximum[value='']"
    assert_select "[data-annonce-field-answered-value=true]"
    assert_equal [ 700, 300 ], figures(@second)
  end

  test "a bid also replaces the price panel with its leader and the history with the new line" do
    @first.update_columns(persona_name: "Bob")
    sign_in(@first)
    post_bid("300")

    assert_select "turbo-stream[action=replace][target=annonce-figures] .market-listing__leader", /Leading:\s*Bob/
    assert_select "turbo-stream[action=replace][target=annonce-history] .market-history__line--bid", count: 1
  end

  test "a bid beaten at once names the new price and minimum, focuses the field and shows no other maximum" do
    bid(@first, 300)
    sign_in(@second)
    post_bid("250", drawn_minimum: "210")

    assert_equal "ANOTHER PLAYER HAD A HIGHER MAXIMUM", answer_title
    assert_select "#annonce-bid[data-focus=field]"
    assert_select "#annonce-answer .picoin-amount__figure", text: "263"
    assert_select "#annonce-answer .picoin-amount__figure", text: "277"
    assert_select "input#annonce-maximum[value=''][aria-describedby~=annonce-answer]"
    assert_no_match(/>300</, response.body)
  end

  test "an equal maximum reads its own title" do
    bid(@first, 300)
    sign_in(@second)
    post_bid("300", drawn_minimum: "210")

    assert_equal "ANOTHER PLAYER HAD ALREADY OFFERED THIS MAXIMUM", answer_title
  end

  test "a leader's raise keeps the price" do
    bid(@first, 300)
    sign_in(@first)
    post_bid("350", drawn_minimum: "301")

    assert_equal "MAXIMUM RAISED", answer_title
    assert_select "#annonce-answer .picoin-amount__figure", text: "350"
    assert_equal [ 650, 350 ], figures(@first)
  end

  test "below the minimum names it, and says the price changed when the drawn minimum differs" do
    bid(@first, 300)
    sign_in(@second)

    post_bid("150", drawn_minimum: "210")
    assert_response :unprocessable_content
    assert_equal "At least 210 is needed.", refusal
    assert_select "input#annonce-maximum[value='150'][aria-invalid=true][aria-describedby~=annonce-error]"

    post_bid("150", drawn_minimum: "200")
    assert_equal "The price just changed. At least 210 is needed now.", refusal

    post_bid("150", locale: :fr, drawn_minimum: "200")
    assert_equal "Le prix vient de changer. Il faut maintenant au moins 210.", refusal
  end

  test "more than available names the fresh figure and keeps the text" do
    sign_in(@second)
    post_bid("1001")

    assert_equal "You can commit at most 1,000.", refusal
    assert_select "input#annonce-maximum[value='1,001']"
  end

  test "an invalid amount is refused with the text kept" do
    sign_in(@second)
    post_bid("3x0")

    assert_equal "Enter a whole number of PiCoins, above zero.", refusal
    assert_select "input#annonce-maximum[value='3x0']"
  end

  test "a maximum grouped by thousands is placed at that amount" do
    sign_in(@second)
    fund!(@second, 9_000)
    post_bid("3,000")
    assert_equal "YOU ARE LEADING", answer_title

    post_bid("3 500", drawn_minimum: "3001")
    assert_equal "MAXIMUM RAISED", answer_title
    assert_equal [ 6_500, 3_500 ], figures(@second)
  end

  test "a maximum grouped wrongly is refused with the text kept" do
    sign_in(@second)

    [ "12,5", "30,0000" ].each do |maximum|
      assert_no_difference -> { bid_count } do
        post_bid(maximum)
      end
      assert_equal "Enter a whole number of PiCoins, above zero.", refusal
      assert_select "input#annonce-maximum[value=?]", maximum
    end
  end

  test "a refused maximum comes back grouped in the page's locale" do
    sign_in(@second)
    post_bid("100001", locale: :fr)

    assert_select "input#annonce-maximum[value=?]", "100\u00A0001"
  end

  test "a closed market reads its text" do
    sign_in(@second)
    close_market!
    post_bid("300")
    assert_equal "The market is closed for now.", refusal
  end

  test "an auction that ended replaces the region with the outcome and the not-recorded line" do
    sign_in(@second)
    @listing.update_columns(ends_at: 1.minute.ago)
    post_bid("300")

    assert_response :unprocessable_content
    assert_select "#annonce-bid .market-outcome--closing", "Closing…"
    assert_select "#annonce-bid .market-bid__note", "Your amount was not recorded."
    assert_select "#annonce-bid[data-focus=heading]"
    assert_select "#annonce-bid form", false
  end

  test "the 21st bid of a minute is throttled with the amount kept" do
    sign_in(@second)

    with_counting_rate_limit(Market::BidsController) do
      20.times { post_bid("1") }
      assert_response :unprocessable_content
      post_bid("1")
    end

    assert_response :too_many_requests
    assert_equal "Too many bids at once. Wait a moment.", refusal
    assert_select "input#annonce-maximum[value='1']"
  end

  test "a plain form post redirects to the Annonce" do
    sign_in(@second)
    post market_listing_bids_path(locale: :en, token: @listing.token), params: { maximum: "300" }

    assert_redirected_to market_listing_path(locale: :en, token: @listing.token)
    assert_response :see_other
  end

  test "no response carries a database id" do
    sign_in(@second)
    post_bid("300")

    assert_no_match(/(?:id|listing|bid)[-_=:"]#{@listing.id}\b/, response.body)
    assert_select "[style]", false
  end

  test "a bid sent as the market is suspended places nothing and answers with the banner and the disabled form" do
    sign_in(@second)
    close_market!(first_opened_at: 1.day.ago)

    nothing_changes { post_bid("300") }

    assert_response :unprocessable_content
    assert_select "turbo-stream[action=update][target=annonce-suspension] #market-suspended-banner", 1
    assert_select "turbo-stream[action=replace][target=annonce-bid]", 1
    assert_select "#annonce-bid[data-focus=refusal]"
    assert_select "#annonce-bid input#annonce-maximum[disabled]"
    assert_select "#annonce-bid input#annonce-maximum[value]", false
    assert_select "#annonce-bid p#annonce-error[role=alert][tabindex='-1'][data-focus-name=refusal]", "The market is closed for now."
    assert_select "#annonce-bid dialog", false
  end

  test "the suspended refusal reads in French" do
    sign_in(@second)
    close_market!(first_opened_at: 1.day.ago)

    post_bid("300", locale: :fr)

    assert_equal "Le marché est suspendu pour le moment.", refusal
  end

  test "a successful bid clears the suspension slot" do
    sign_in(@second)
    post_bid("300")

    assert_response :success
    assert_select "turbo-stream[action=update][target=annonce-suspension] #market-suspended-banner", false
  end
end
