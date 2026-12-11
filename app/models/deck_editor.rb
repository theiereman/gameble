class DeckEditor
  Entry = Data.define(:ref, :game, :title, :season_number, :cost, :attack, :defence, :rarity, :card)

  PAGE_SIZE = 24
  SORTS = %w[attack defence cost].freeze
  DIRECTIONS = %w[desc asc].freeze

  attr_reader :deck

  def initialize(player, deck:, locale:, name: nil, draft: nil)
    @player = player
    @deck = deck
    @locale = locale
    @name = name
    @draft = draft
  end

  def name = @name || deck&.name.to_s

  # The cards, the dearest first, packed from place 1, the empty places after them.
  def places
    @places ||= begin
      entries = entries_of(place_ids.compact)
      held = place_ids.filter_map { entries[it] }.sort_by { [ -it.cost, it.ref.to_s ] }
      held + [ nil ] * (Game::DeckLimits.places - held.size)
    end
  end

  def cost = places.compact.sum(&:cost)

  def made_by_game? = deck.present? && deck.recipe.present? && deck.edited_at.nil?

  def collection_size = candidates.size

  def page(number, sort:, dir:, filters: DeckFilters.new)
    sorted = sorted(filters.call(candidates), sort, dir)
    slice = sorted.slice((number - 1) * PAGE_SIZE, PAGE_SIZE) || []
    entries = entries_of(slice.map(&:card_season_id))
    Page.new(entries: slice.map { entries[it.card_season_id] }, more: sorted.size > number * PAGE_SIZE, count: sorted.size)
  end

  Page = Data.define(:entries, :more, :count)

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

    def sorted(cards, sort, dir)
      sort = "attack" unless SORTS.include?(sort)
      sign = dir == "asc" ? 1 : -1
      cards.sort_by { [ sign * (sort == "cost" ? it.cost : it.public_send(sort)), it.card_season_id ] }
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
