class DeckList
  Thumb = Data.define(:image_url, :attack, :defence, :rarity)

  Row = Data.define(:token, :name, :count, :cost, :made_by_game, :over_budget, :thumbs, :defence) do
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
      decks.map { |deck| row(deck, views) }
    end
  end

  def choices = rows

  def count = decks.size

  def incomplete_count = rows.count { !it.complete? }

  def limit = @limit ||= Game::Capacity.limit(@player, :deck)

  def room_left? = count < limit

  def fieldable? = @fieldable ||= Game::PlayerDecks.fieldable?(@player)

  def slot_offer = Game::SlotOffer.call(:deck, limit:, used: count)

  private
    def decks = @decks ||= Game::PlayerDecks.listing(@player)

    def covers(places) = places + [ nil ] * [ Game::DeckLimits.required - places.size, 0 ].max

    def row(deck, views)
      thumbs = covers(deck.places).map { |id| views[id]&.then { Thumb.new(image_url: it.image_url, attack: it.attack, defence: Game::LanesRules.play_defence(it.defence), rarity: it.rarity) } }
      Row.new(token: deck.token, name: deck.name, count: deck.places.size, cost: deck.cost, made_by_game: deck.made_by_game, over_budget: deck.over_budget, thumbs:,
        defence: average_defence(thumbs))
    end

    def average_defence(thumbs)
      values = thumbs.filter_map { it&.defence }
      values.empty? ? 0.0 : values.sum.fdiv(values.size)
    end
end
