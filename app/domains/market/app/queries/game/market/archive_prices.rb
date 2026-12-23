module Game
  module Market
    # The Archives' prices, one per rarity for a whole week from Monday 00:00 UTC: a coefficient times the rarity's reference. The reference is
    # the median auction sale of the rarity over 90 days, its top and bottom tenth left out, from five sales; under five, the back-office
    # reference, else a default. Each Monday the coefficient drops a fifth when little of last week's list sold, and rises a fifth when much did.
    module ArchivePrices
      REFERENCES = { common: 35, uncommon: 100, rare: 150, epic: 1_650, legendary: 4_000 }.freeze
      REFERENCE_DAYS = 90
      MINIMUM_SALES = 5
      TRIMMED = Rational(1, 10)
      STARTING_COEFFICIENT = 2
      COEFFICIENTS = 1..10
      STEADY_SHARES = Rational(1, 4)..Rational(1, 2)
      FIRST_JUDGED_WEEK = Time.utc(2026, 12, 28)
      WEEKLY_STEP = Rational(1, 5)
      ENTRUSTMENT_FLOOR = 5

      def self.week_start(now = Time.current) = now.utc.beginning_of_week

      # The week's price of every rarity.
      def self.call(settings, now: Time.current)
        week = week_start(now)
        Rails.cache.fetch([ "archive-prices", settings.token, week.to_i ], expires_in: 1.week) do
          coefficient = coefficient(week)
          SettingsRules::RARITIES.index_with { [ (coefficient * reference(settings, it, week)).round, floor(settings, it) ].max }
        end
      end

      # The least a Brotherhood auction of the rarity opens at.
      def self.reserve(settings, rarity, now: Time.current)
        [ COEFFICIENTS.begin * reference(settings, rarity, week_start(now)), floor(settings, rarity) ].max
      end

      # The shop already sells as dear as it may: destroying more is up to the amounts entrusting mints.
      def self.at_ceiling?(now = Time.current) = week_coefficient(now) >= COEFFICIENTS.end

      def self.week_coefficient(now = Time.current) = coefficient(week_start(now))

      def self.reference(settings, rarity, week)
        sold = EditionPrice.rarity_prices(rarity, since: week - REFERENCE_DAYS.days, before: week).sort
        cut = (sold.size * TRIMMED).floor
        return Median.of(sold[cut...(sold.size - cut)]) if sold.size >= MINIMUM_SALES

        settings.archive_price(rarity) || REFERENCES.fetch(rarity)
      end

      def self.floor(settings, rarity) = ENTRUSTMENT_FLOOR * settings.entrustment(rarity)

      # Starts once the Archives first sold a card; a week priced before the rule existed says nothing of these prices.
      def self.coefficient(week)
        first = ArchiveWithdrawal.minimum(:created_at) or return STARTING_COEFFICIENT
        coefficient = Rational(STARTING_COEFFICIENT)
        judged = [ week_start(first), FIRST_JUDGED_WEEK ].max
        while judged < week
          coefficient = step(coefficient, sold_share(judged))
          judged += 1.week
        end
        coefficient
      end

      def self.step(coefficient, share)
        factor = if share < STEADY_SHARES.begin then 1 - WEEKLY_STEP
        elsif share > STEADY_SHARES.end then 1 + WEEKLY_STEP
        else 1
        end
        (coefficient * factor).clamp(COEFFICIENTS.begin, COEFFICIENTS.end)
      end

      # The share of the week's list that found at least one buyer.
      def self.sold_share(week)
        sold = ArchiveWithdrawal.where(created_at: week...(week + 1.week)).distinct.count(:card_season_id)
        Rational(sold, list_size(week))
      end

      def self.list_size(week)
        versions = Settings.order(:id)
        (versions.where(created_at: ...(week + 1.week)).last || versions.first).archive_list_size
      end

      private_class_method :reference, :floor, :coefficient, :step, :sold_share, :list_size
    end
  end
end
