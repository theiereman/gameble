require_relative "../../app/domains/game/test/support/friendships"
require_relative "decks"
require_relative "../../app/domains/game/test/support/holdings"

module DeckBlockScenario
  extend ActiveSupport::Concern

  include Friendships
  include Decks
  include Holdings

  included do
    setup do
      @player = accounts_players(:player)
      @friend = accounts_players(:moderator)
      make_friends(@player, @friend)
      @card, @wanted = ranked_cards(@player, 2, quantity: 2)
      hold(@friend, @wanted)
      @deck = Game::CreateDeck.new.call(player: @player, name: "Vieux briscards").value!
      Game::AddCardToDeck.new.call(player: @player, token: @deck.token, card_season_id: @card).value!
    end
  end

  def assert_deck_block_kept
    assert_equal 0, reserved_copies_of(@player, @card)
    assert_equal({ 1 => @card }, Game::DeckSlots.call(@deck))
  end
end
