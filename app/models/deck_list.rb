class DeckList
  Thumb = Data.define(:image_url, :attack, :defence)

  Row = Data.define(:token, :name, :count, :cost, :made_by_game, :thumbs) do
    def complete? = count == Game::Deck::SLOTS.size
  end

  def initialize(player, locale:)
    @player = player
    @locale = locale
  end

  def rows
    @rows ||= begin
      views = Catalog::CardViews.call(decks.flat_map { it.places.compact }, locale: @locale)
      decks.map { |deck| row(deck, views) }
    end
  end

  def count = decks.size

  def limit = @limit ||= Game::Capacity.limit(@player, :deck)

  def room_left? = count < limit

  def fieldable? = @fieldable ||= Game::PlayerDecks.fieldable?(@player)

  def slot_offer = Game::SlotOffer.call(:deck, limit:, used: count)

  private
    def decks = @decks ||= Game::PlayerDecks.listing(@player)

    def row(deck, views)
      thumbs = deck.places.map { |id| views[id]&.then { Thumb.new(image_url: it.image_url, attack: it.attack, defence: it.defence) } }
      Row.new(token: deck.token, name: deck.name, count: deck.places.compact.size, cost: deck.cost, made_by_game: deck.made_by_game, thumbs:)
    end
end
