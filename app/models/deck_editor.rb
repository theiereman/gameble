class DeckEditor
  Entry = Data.define(:ref, :game, :title, :season_number, :cost, :card)

  PAGE_SIZE = 24
  SORTS = %w[attack defence cost].freeze
  DIRECTIONS = %w[desc asc].freeze

  attr_reader :deck

  def initialize(player, deck:, locale:)
    @player = player
    @deck = deck
    @locale = locale
  end

  def places
    @places ||= begin
      entries = entries_of(place_ids.compact)
      place_ids.map { entries[it] }
    end
  end

  def count = places.compact.size

  def cost = places.compact.sum(&:cost)

  def made_by_game? = deck.recipe.present? && deck.edited_at.nil?

  def collection_size = candidates.size

  def page(number, sort:, dir:)
    sorted = sorted(sort, dir)
    slice = sorted.slice((number - 1) * PAGE_SIZE, PAGE_SIZE) || []
    entries = entries_of(slice.map(&:card_season_id))
    Page.new(entries: slice.map { entries[it.card_season_id] }, more: sorted.size > number * PAGE_SIZE)
  end

  Page = Data.define(:entries, :more)

  private
    def candidates = @candidates ||= Game::OwnedCandidates.call(@player)

    def place_ids = @place_ids ||= Game::EffectiveDeck.for(deck, candidates)

    def sorted(sort, dir)
      sort = "attack" unless SORTS.include?(sort)
      sign = dir == "asc" ? 1 : -1
      candidates.sort_by { [ sign * (sort == "cost" ? it.cost : it.public_send(sort)), it.card_season_id ] }
    end

    def entries_of(card_season_ids)
      costs = candidates.to_h { [ it.card_season_id, it.cost ] }
      Catalog::CardViews.call(card_season_ids, locale: @locale).to_h do |id, view|
        ref = Game::Market::EntrustableCopies.ref(view.id, view.season_number)
        [ id, Entry.new(ref:, game: view.id, title: view.title, season_number: view.season_number, cost: costs.fetch(id), card: view) ]
      end
    end
end
