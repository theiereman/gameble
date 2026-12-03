class DeckEditor
  Entry = Data.define(:ref, :game, :title, :season_number, :cost, :attack, :defence, :rarity, :card)

  PAGE_SIZE = 24
  SORTS = %w[attack defence cost].freeze
  DIRECTIONS = %w[desc asc].freeze

  attr_reader :deck

  def initialize(player, deck:, locale:, name: nil, draft: nil, query: "")
    @player = player
    @deck = deck
    @locale = locale
    @name = name
    @draft = draft
    @asked = { rarities: [], genres: [], query: }
  end

  def name = @name || deck&.name.to_s

  # The cards packed from place 1, the empty places after them.
  def places
    @places ||= begin
      entries = entries_of(place_ids.compact)
      held = place_ids.filter_map { entries[it] }
      held + [ nil ] * (Game::Deck::SLOTS.size - held.size)
    end
  end

  def cost = places.compact.sum(&:cost)

  def averages = @averages ||= Catalog::DuelAverages.call

  def made_by_game? = deck.present? && deck.recipe.present? && deck.edited_at.nil?

  def collection_size = shown.size

  def grid
    return @grid if defined?(@grid)

    season = Catalog::PublishedSeason.call
    @grid = season && Catalog::CollectionGrid.call(season:, cards: Catalog::CardSeason.where(id: candidates.map(&:card_season_id)), locale: @locale, **@asked)
  end

  def query = @asked[:query]

  def filtered? = grid.present? && query.present?

  def filters = { q: query }.compact_blank

  def page(number, sort:, dir:)
    sorted = sorted(sort, dir)
    slice = sorted.slice((number - 1) * PAGE_SIZE, PAGE_SIZE) || []
    entries = entries_of(slice.map(&:card_season_id))
    Page.new(entries: slice.map { entries[it.card_season_id] }, more: sorted.size > number * PAGE_SIZE)
  end

  Page = Data.define(:entries, :more)

  private
    def candidates = @candidates ||= Game::OwnedCandidates.call(@player)

    def place_ids
      @place_ids ||= if @draft
        owned = candidates.to_set(&:card_season_id)
        @draft.select { owned.include?(it) }
      else
        deck ? Game::EffectiveDeck.for(deck, candidates) : []
      end
    end

    def shown
      @shown ||= if filtered?
        ids = grid.card_seasons.pluck(:id).to_set
        candidates.select { ids.include?(it.card_season_id) }
      else
        candidates
      end
    end

    def sorted(sort, dir)
      sort = "attack" unless SORTS.include?(sort)
      sign = dir == "asc" ? 1 : -1
      shown.sort_by { [ sign * (sort == "cost" ? it.cost : it.public_send(sort)), it.card_season_id ] }
    end

    def entries_of(card_season_ids)
      costs = candidates.to_h { [ it.card_season_id, it.cost ] }
      Catalog::CardViews.call(card_season_ids, locale: @locale).to_h do |id, view|
        ref = Game::Market::EntrustableCopies.ref(view.id, view.season_number)
        [ id, Entry.new(ref:, game: view.id, title: view.title, season_number: view.season_number, cost: costs.fetch(id),
          attack: view.attack, defence: view.defence, rarity: view.rarity, card: view) ]
      end
    end
end
