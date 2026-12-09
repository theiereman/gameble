module Game
  module Market
    # The wanted table: the set-apart copies the market sells that are still free, one line per edition, best order first,
    # then the most seekers, the highest entrustment value and the ref; a line reads the prices of the orders that would back its auction.
    module WantedTable
      Line = Data.define(:card_season_id, :ref, :rarity, :copies, :seekers, :backing, :price, :value, :minimum, :stamp) do
        def best_price = backing.first
      end

      def self.call(player, copies:, settings:, now: Time.current)
        editions = free_editions(player, copies)
        return [] if editions.empty?

        ids = editions.map(&:first)
        counts = WantedCounts.call(editions.map(&:second).uniq, except: player.id)
        prices = EditionPrices.call(ids)
        backing = EligibleOrders.prices(ids, except: player.id, now:)
        lines = editions.map do |id, card_id, slug, season_number, tier, free|
          rarity = Catalog::Rarity::TIERS.fetch(tier)
          Line.new(card_season_id: id, ref: EntrustableCopies.ref(slug, season_number), rarity:, copies: [ copies.fetch(id), free ].min,
            seekers: counts[[ card_id, rarity.to_s ]], backing: backing.fetch(id, []),
            price: prices.fetch(id, EditionPrices::NO_SALE), value: settings.entrustment(rarity), minimum: settings.minimum_price(rarity), stamp: settings.stamp(rarity))
        end
        lines.sort_by { [ it.best_price ? -it.best_price : 1, -it.seekers, -it.value, it.ref ] }
      end

      def self.free_editions(player, copies)
        wanted = copies.select { |_, count| count.to_i.positive? }
        return [] if wanted.empty?

        held = Game::HoldingFacts.call
        quantity = held.arel_table
        held.joins(EditionJoins.editions(on: held.table_name)).where(player_id: player.id, card_season_id: wanted.keys).where(quantity[:quantity].gt(quantity[:reserved]))
          .where(editions: { rarity: SoldRarities.tiers })
          .pluck("editions.id", "editions.card_id", "cards.slug", "editions.season_number", "editions.rarity", Arel.sql("#{held.table_name}.quantity - #{held.table_name}.reserved"))
      end
      private_class_method :free_editions
    end
  end
end
