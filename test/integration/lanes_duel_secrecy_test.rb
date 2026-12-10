require "test_helper"
require_relative "../support/steam_sign_in"
require_relative "../../app/domains/game/test/support/lanes_duels"

# Between one seat's commit and the reveal, nothing the other seat can read names the committed cards or lanes.
class LanesDuelSecrecyTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include SteamSignIn
  include LanesDuels

  setup do
    befriended_with_decks
    @lea.update!(persona_name: "Lea")
    @hugo.update!(persona_name: "Hugo")
    @duel = rigged_lanes_duel(challenger: [ 3, 2 ], opponent: [ 1, 3 ])
    clear_enqueued_jobs
  end

  def seat_of_player(player) = @duel.seats.reload.find { it.player_id == player.id }

  def stream(player, locale) = ActionCable.server.pubsub.broadcasts(DuelStream.name(seat_of_player(player).stream_key, locale))

  # The messages the stream job sends one seat in one locale now.
  def pushed(player, locale)
    seen = stream(player, locale).size
    DuelStreamJob.perform_now(@duel.id)
    JSON.parse(stream(player, locale).drop(seen).sole)
  end

  def page(player, locale)
    sign_in(player)
    get duel_path(token: @duel.token, locale:)
    assert_response :success
    response.body
  end

  def readable(html)
    document = Nokogiri::HTML5.fragment(html.sub(/\A<turbo-stream[^>]*><template>/, "").delete_suffix("</template></turbo-stream>"))
    document.css(".lanes-board__ready, [data-duel-lanes-link-target=friend], .lanes-clock, meta[name=csrf-token], meta[name=csp-nonce]").remove
    document.css("[nonce]").each { it.remove_attribute("nonce") }
    document.css("[data-duel-lanes-region=theirs]").each { it["aria-label"] = it["aria-label"].sub(/, (has placed their cards|a posé ses cartes)\z/, "") }
    document.css("[data-move-number]").each { it.remove_attribute("data-move-number") }
    document.css("input[name=authenticity_token]").each { it.remove }
    document.to_html.squish.gsub("> <", "><")
  end

  def everything_the_other_seat_reads
    I18n.available_locales.flat_map { |locale| [ readable(pushed(@hugo, locale)), readable(page(@hugo, locale)) ] }
  end

  def place(player, *cards)
    Game::PlaceCards.new.call(player:, token: @duel.token, turn: 1, cards: cards.map { |card, lane| { card:, lane: } }).value!
  end

  def lanes(html, side)
    board = Nokogiri::HTML5.fragment(html)
    board.css("template").remove
    board.css(".lanes-lane__side--#{side}").map { |lane| lane.css(".card").map { it.text.squish } }
  end

  test "the committed cards show to their own seat alone until the reveal, then to both alike" do
    before = everything_the_other_seat_reads
    own_before = readable(pushed(@lea, :en))

    assert_enqueued_with(job: DuelStreamJob, args: [ @duel.id ]) { place(@lea, [ 0, 1 ], [ 1, 3 ]) }

    assert_equal before, everything_the_other_seat_reads
    I18n.available_locales.each { assert_includes pushed(@hugo, it), "lanes-board__ready" }
    own = pushed(@lea, :en)
    assert_not_equal own_before, readable(own)
    assert_equal [ 1, 0, 1 ], lanes(own[/<template>(.*)<\/template>/m, 1], :mine).map(&:size)

    event = Rails.configuration.event_store.read.of_type(Game::DuelCardsPlaced).to_a.sole
    assert_equal %i[duel_id role turn], event.data.keys.sort
    lea_export, hugo_export = [ @lea, @hugo ].map { PlayerExport.new(it, locale: :en).to_h.fetch(:ongoingDuels).sole }
    assert_equal [ 1, 3 ], lea_export[:you][:placed].map { it[:lane] }
    assert_nil hugo_export[:you][:placed]
    assert_not hugo_export[:opponent].key?(:placed)
    assert_empty hugo_export[:journal]

    place(@hugo, [ 0, 2 ])

    I18n.available_locales.each do |locale|
      lea, hugo = [ @lea, @hugo ].map { page(it, locale) }
      assert_equal lanes(lea, :mine), lanes(hugo, :theirs)
      assert_equal lanes(lea, :theirs), lanes(hugo, :mine)
      assert_equal [ 1, 0, 1 ], lanes(hugo, :theirs).map(&:size)
    end
  end

  test "a board pushed once the duel is over has its scores and no turn, budget or button" do
    Game::LoseByRemoval.new.call(player: @hugo).value!

    html = pushed(@lea, :en)

    assert_includes html, "lanes-result__figure"
    assert_no_match(/lanes-board__turn|lanes-player__budget|lanes-player__reveal/, html)
  end

  test "the bot's seat is sent nothing" do
    end_duel(@duel)
    duel = Game::StartPracticeDuel.new.call(player: @lea).value!
    seats = duel.seats.reload.index_by(&:role)

    DuelStreamJob.perform_now(duel.id)

    I18n.available_locales.each do |locale|
      assert_equal 1, ActionCable.server.pubsub.broadcasts(DuelStream.name(seats["challenger"].stream_key, locale)).size
      assert_empty ActionCable.server.pubsub.broadcasts(DuelStream.name(seats["opponent"].stream_key, locale))
    end
  end
end
