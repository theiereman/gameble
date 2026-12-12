# What narrows the cards the deck editor lists: rarities, ranges of the duel values, and the credits a card must fit in.
class DeckFilters
  STATS = %w[attack defence cost].freeze
  BOUNDS = STATS.product(%w[min max]).map { |stat, bound| "#{bound}_#{stat}" }.freeze

  attr_reader :rarities, :credits

  def initialize(params = {})
    @rarities = Catalog::Rarity::TIERS.values.map(&:to_s) & Array(params[:rarity]).map(&:to_s)
    @bounds = BOUNDS.index_with { narrowing(it, params[it]) }.compact
    @fits = params[:fits] == "1"
    @credits = whole(params[:credits]) || Game::DeckLimits.budget
  end

  def fits? = @fits

  def bound(name) = @bounds[name]

  def any? = rarities.any? || @bounds.any? || fits?

  def to_params
    { rarity: rarities.presence, fits: ("1" if fits?), credits: (credits if fits?), **@bounds.symbolize_keys }.compact
  end

  def call(candidates)
    kept = candidates.select { in_ranges?(it) && (!fits? || it.cost <= credits) }
    rarities.any? ? of_rarities(kept) : kept
  end

  private
    def whole(value) = Integer(value.to_s, 10, exception: false)

    def narrowing(name, param)
      side, stat = name.split("_")
      value = whole(param)
      range = Game::DeckLimits.value_ranges.fetch(stat)
      value if value && (side == "min" ? value > range.begin : value < range.end)
    end

    def in_ranges?(card)
      STATS.all? do |stat|
        value = stat == "defence" ? Game::LanesRules.play_defence(card.defence) : card.public_send(stat)
        value >= (bound("min_#{stat}") || value) && value <= (bound("max_#{stat}") || value)
      end
    end

    def of_rarities(candidates)
      tiers = Catalog::CardSeasonTiers.call(candidates.map(&:card_season_id))
      asked = rarities.map { Catalog::Rarity::TIERS.key(it.to_sym) }
      candidates.select { asked.include?(tiers[it.card_season_id]) }
    end
end
