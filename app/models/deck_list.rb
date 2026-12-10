class DeckList
  Thumb = Data.define(:image_url, :attack, :defence, :rarity)

  Row = Data.define(:token, :name, :count, :cost, :made_by_game, :over_budget, :thumbs, :stats) do
    def complete? = count >= Game::DeckLimits.required

    def excess = [ cost - Game::DeckLimits.budget, 0 ].max

    def pickable? = complete? && !over_budget
  end

  def initialize(player, locale:)
    @player = player
    @locale = locale
  end

  def rows
    @rows ||= begin
      views = Catalog::CardViews.call(decks.flat_map(&:places), locale: @locale)
      averages = Catalog::DuelAverages.call if decks.any?
      decks.map { |deck| row(deck, views, averages) }
    end
  end

  def count = decks.size

  def incomplete_count = rows.count { !it.complete? }

  def limit = @limit ||= Game::Capacity.limit(@player, :deck)

  def room_left? = count < limit

  def fieldable? = @fieldable ||= Game::PlayerDecks.fieldable?(@player)

  def slot_offer = Game::SlotOffer.call(:deck, limit:, used: count)

  private
    def decks = @decks ||= Game::PlayerDecks.listing(@player)

    def covers(places) = places + [ nil ] * [ Game::DeckLimits.required - places.size, 0 ].max

    def row(deck, views, averages)
      thumbs = covers(deck.places).map { |id| views[id]&.then { Thumb.new(image_url: it.image_url, attack: it.attack, defence: it.defence, rarity: it.rarity) } }
      Row.new(token: deck.token, name: deck.name, count: deck.places.size, cost: deck.cost, made_by_game: deck.made_by_game, over_budget: deck.over_budget, thumbs:,
        stats: DeckStats.of(thumbs, averages))
    end
end
