class DeckEditor
  Entry = Data.define(:ref, :game, :title, :season_number, :image_url, :trump_stat, :availability, :percentiles, :moves, :card) do
    def available? = availability == :available
  end

  Move = Data.define(:stat, :from, :to) do
    def up? = to > from
  end

  FIRST_PAGE = 24

  attr_reader :deck

  def initialize(player, deck:, locale:)
    @player = player
    @deck = deck
    @locale = locale
  end

  def entries
    @entries ||= by_card_season.values.sort_by { [ -(it.percentiles[:popularity] || -1), it.title.downcase, it.season_number ] }
  end

  def slots
    Game::Deck::SLOTS.map { by_card_season[slotted[it]] }
  end

  def count = slotted.size

  def coverage = @coverage ||= Game::DeckCoverage.new(@deck)

  def in_deck?(entry) = deck_refs.include?(entry.ref)

  def on_first_page?(position) = position < FIRST_PAGE

  def drawn_at_first?(entry, position) = on_first_page?(position) || in_deck?(entry)

  def entries_for(refs)
    wanted = Game::Market::EntrustableCopies.resolve(refs).values & owned_card_seasons
    entries_by_card_season(wanted).values
  end

  private
    def held = @held ||= Game::HeldCopies.call(@player)

    def slotted = @slotted ||= Game::DeckSlots.call(@deck)

    def decked_elsewhere = @decked_elsewhere ||= Game::DeckedEditions.call(@player, except: @deck)

    def deck_refs = @deck_refs ||= slotted.values.filter_map { by_card_season[it]&.ref }.to_set

    def owned_card_seasons = held.keys | slotted.values

    def by_card_season = @by_card_season ||= entries_by_card_season(owned_card_seasons)

    def entries_by_card_season(card_season_ids)
      views = Catalog::CardViews.call(card_season_ids, locale: @locale)
      profiles = Game::DuelProfiles.call(views.keys).select { |_, profile| profile.ranked? }
      views.to_h { |card_season_id, view| [ card_season_id, entry(card_season_id, view, profiles[card_season_id]) ] }
    end

    def entry(card_season_id, view, profile)
      Entry.new(ref: Game::Market::EntrustableCopies.ref(view.id, view.season_number), game: view.id, title: view.title,
        season_number: view.season_number, image_url: view.image_url, trump_stat: profile&.trump_stat, availability: availability(card_season_id, profile),
        percentiles: percentiles(profile), moves: moves(profile), card: view)
    end

    def percentiles(profile)
      Game::DuelStat::STATS.index_with { |stat| profile&.stat(stat)&.percentile&.to_f }
    end

    def moves(profile)
      return [] if profile.nil?

      profile.stats.select(&:moved?).map { Move.new(stat: it.name, from: it.weekly_percentile.round, to: it.percentile.round) }
    end

    def availability(card_season_id, profile)
      if slotted.value?(card_season_id)
        :available
      elsif !profile&.ranked?
        :unranked
      elsif (held[card_season_id]&.free || 0) < 1 && !decked_elsewhere.include?(card_season_id)
        :reserved
      else
        :available
      end
    end
end
