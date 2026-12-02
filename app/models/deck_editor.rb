class DeckEditor
  Entry = Data.define(:ref, :game, :title, :season_number, :availability, :card) do
    def available? = availability == :available
  end

  FIRST_PAGE = 24

  attr_reader :deck

  def initialize(player, deck:, locale:)
    @player = player
    @deck = deck
    @locale = locale
  end

  def entries
    @entries ||= by_card_season.values.sort_by { [ it.title.downcase, it.season_number ] }
  end

  def first_page = entries.first(FIRST_PAGE)

  def entries_for(refs)
    wanted = Game::Market::EntrustableCopies.resolve(refs).values & owned_card_seasons
    entries_by_card_season(wanted).values
  end

  def slots
    Game::Deck::SLOTS.map { by_card_season[slotted[it]] }
  end

  def count = slotted.size

  def in_deck?(entry) = deck_refs.include?(entry.ref)

  private
    def held = @held ||= Game::HeldCopies.call(@player)

    def slotted = @slotted ||= Game::DeckSlots.call(@deck)

    def decked_elsewhere = @decked_elsewhere ||= Game::DeckedEditions.call(@player, except: @deck)

    def deck_refs = @deck_refs ||= slotted.values.filter_map { by_card_season[it]&.ref }.to_set

    def owned_card_seasons = held.keys | slotted.values

    def by_card_season = @by_card_season ||= entries_by_card_season(owned_card_seasons)

    def entries_by_card_season(card_season_ids)
      views = Catalog::CardViews.call(card_season_ids, locale: @locale)
      views.to_h { |card_season_id, view| [ card_season_id, entry(card_season_id, view) ] }
    end

    def entry(card_season_id, view)
      Entry.new(ref: Game::Market::EntrustableCopies.ref(view.id, view.season_number), game: view.id, title: view.title,
        season_number: view.season_number, availability: availability(card_season_id, view), card: view)
    end

    def availability(card_season_id, view)
      if slotted.value?(card_season_id)
        :available
      elsif view.attack.nil?
        :unranked
      elsif (held[card_season_id]&.free || 0) < 1 && !decked_elsewhere.include?(card_season_id)
        :reserved
      else
        :available
      end
    end
end
