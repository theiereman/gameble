module Game
  module Market
    # Per goal, the cards it misses that the market sells and the player has no open order on, in set order, as card views:
    # nothing for a visitor or while the market is not open.
    module CardsToOrder
      Neighbours = Data.define(:before, :after)

      def self.call(player, needs, locale:) = views_by_card(player, needs, locale:).transform_values(&:values)

      def self.around(player, need, card_id, locale:)
        ranks = need.card_ids.each_with_index.to_h
        rank = ranks.fetch(card_id, -1)
        others = views_by_card(player, [ need ], locale:).fetch(need.goal_id, {}).except(card_id)
        before, after = others.partition { |other_id, _view| ranks.fetch(other_id) < rank }
        Neighbours.new(before: before.map(&:last), after: after.map(&:last))
      end

      def self.views_by_card(player, needs, locale:)
        return {} if player.nil? || needs.all? { it.missing_card_ids.empty? } || !MarketState.call.open?

        ordered = Order.open_at(Time.current).where(player_id: player.id).pluck(:card_id).to_set
        sold = SoldRarities.of_cards(needs.flat_map(&:missing_card_ids))
        missing = needs.to_h { |need| [ need.goal_id, need.missing_card_ids.select { sold.key?(it) && !ordered.include?(it) } ] }
        faces = Catalog::LatestPublishedCardSeasons.call(missing.values.flatten)
        views = Catalog::CardViews.call(faces.values, locale:)
        missing.transform_values { |card_ids| card_ids.index_with { views[faces[it]] }.compact }
      end

      private_class_method :views_by_card
    end
  end
end
