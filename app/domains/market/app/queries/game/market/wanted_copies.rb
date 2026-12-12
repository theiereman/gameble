module Game
  module Market
    # A player's free copies the market sells that other players want, one per edition, with how many copies of it they hold,
    # how many want it and the best order that would back its auction, the most sought first, then the best order, then by ref.
    module WantedCopies
      Copy = Data.define(:card_season_id, :card_id, :ref, :rarity, :copies, :seekers, :order)

      def self.call(player, card_id: nil, now: Time.current)
        return [] if player.nil?

        editions = free_editions(player, card_id)
        counts = WantedCounts.call(editions.map(&:second).uniq, except: player.id)
        sought = editions.filter_map do |id, edition_card_id, slug, season_number, tier, copies|
          rarity = Catalog::Rarity::TIERS.fetch(tier)
          seekers = counts[[ edition_card_id, rarity.to_s ]]
          [ id, edition_card_id, EntrustableCopies.ref(slug, season_number), rarity, copies, seekers ] if seekers.positive?
        end
        orders = EligibleOrders.best(sought.map(&:first), except: player.id, now:)
        sought.map { |id, *rest| Copy.new(id, *rest, orders[id]) }.sort_by { [ -it.seekers, -(it.order&.price || 0), it.ref ] }
      end

      def self.free_editions(player, card_id)
        held = Game::HoldingFacts.call
        editions = held.joins(EditionJoins.editions(on: held.table_name)).where(player_id: player.id).where(held.arel_table[:quantity].gt(held.arel_table[:reserved]))
          .where(editions: { rarity: SoldRarities.tiers, card_id: Wanted.select(:card_id) })
        editions = editions.where(editions: { card_id: }) if card_id
        editions.pluck("editions.id", "editions.card_id", "cards.slug", "editions.season_number", "editions.rarity", "#{held.table_name}.quantity")
      end
      private_class_method :free_editions
    end
  end
end
