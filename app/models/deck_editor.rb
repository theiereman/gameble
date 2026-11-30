class DeckEditor
  Entry = Data.define(:ref, :game, :title, :season_number, :trump_stat, :availability, :percentiles, :moves, :card) do
    def available? = availability == :available
  end

  Move = Data.define(:stat, :from, :to) do
    def up? = to > from
  end

  PAGE_SIZE = 24
  BY_TITLE = "title"
  DEFAULT_SORT = "popularity-high"
  ALL_TRUMPS = "all"
  SORTS = [ BY_TITLE, *Game::DeckCoverage::CALLS.map { |stat, direction| Game::DeckCoverage.key(stat, direction) } ].freeze
  TRUMPS = [ ALL_TRUMPS, *Game::DuelStat::STATS.map(&:to_s) ].freeze

  attr_reader :deck, :sort, :trump, :query

  def self.call_value(entry, call)
    stat, direction = call.split("-")
    percentile = entry.percentiles[stat.to_sym]
    return if percentile.nil?

    direction == "low" ? 100 - percentile : percentile
  end

  def self.ordered(entries, call)
    return entries if call == BY_TITLE

    entries.each_with_index.sort_by do |entry, index|
      value = call_value(entry, call)
      [ value.nil? ? 1 : 0, -(value || 0), -(entry.percentiles[:popularity] || -1), index ]
    end.map(&:first)
  end

  def initialize(player, deck:, locale:, sort: nil, trump: nil, query: nil)
    @player = player
    @deck = deck
    @locale = locale
    @sort = SORTS.include?(sort) ? sort : DEFAULT_SORT
    @trump = TRUMPS.include?(trump) ? trump : ALL_TRUMPS
    @query = query.to_s.strip.first(Catalog::CollectionGrid::MAX_QUERY)
  end

  def entries
    @entries ||= by_card_season.values.sort_by { [ -(it.percentiles[:popularity] || -1), it.title.downcase, it.season_number ] }
  end

  def shown = @shown ||= self.class.ordered(entries.select { shows?(it) }, sort)

  def narrowed? = sort != DEFAULT_SORT || trump != ALL_TRUMPS || query.present?

  def recommendations
    return [] if narrowed? || full?

    @recommendations ||= DeckRecommendations.new(entries, placed: slots.compact, calls: coverage.calls).picks
  end

  def slots
    Game::Deck::SLOTS.map { by_card_season[slotted[it]] }
  end

  def count = slotted.size

  def full? = count >= Game::Deck::SLOTS.size

  def coverage = @coverage ||= Game::DeckCoverage.new(@deck)

  def in_deck?(entry) = deck_refs.include?(entry.ref)

  private
    def held = @held ||= Game::HeldCopies.call(@player)

    def slotted = @slotted ||= Game::DeckSlots.call(@deck)

    def decked_elsewhere = @decked_elsewhere ||= Game::DeckedEditions.call(@player, except: @deck)

    def deck_refs = @deck_refs ||= slotted.values.filter_map { by_card_season[it]&.ref }.to_set

    def owned_card_seasons = held.keys | slotted.values

    def by_card_season = @by_card_season ||= entries_by_card_season(owned_card_seasons)

    def shows?(entry)
      (trump == ALL_TRUMPS || entry.trump_stat.to_s == trump) && words.all? { plain(entry.title).include?(it) }
    end

    def words = @words ||= plain(query).split

    def plain(text) = text.unicode_normalize(:nfd).gsub(/\p{M}/, "").downcase

    def entries_by_card_season(card_season_ids)
      views = Catalog::CardViews.call(card_season_ids, locale: @locale)
      profiles = Game::DuelProfiles.call(views.keys).select { |_, profile| profile.ranked? }
      views.to_h { |card_season_id, view| [ card_season_id, entry(card_season_id, view, profiles[card_season_id]) ] }
    end

    def entry(card_season_id, view, profile)
      Entry.new(ref: Game::Market::EntrustableCopies.ref(view.id, view.season_number), game: view.id, title: view.title,
        season_number: view.season_number, trump_stat: profile&.trump_stat, availability: availability(card_season_id, profile),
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
