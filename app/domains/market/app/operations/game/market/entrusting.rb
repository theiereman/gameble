module Game
  module Market
    # Gives free copies to the Archives under the locks the caller holds; returns the mint entry to post.
    module Entrusting
      private

      def values_of(card_season_ids, settings)
        rarities = Catalog::CardSeasonFacts.call.where(id: card_season_ids).pluck(:id, :rarity).to_h
        return Failure(:no_rarity) if card_season_ids.any? { rarities[it].nil? }

        Success(card_season_ids.to_h { |card_season_id| [ card_season_id, settings.entrustment(rarities.fetch(card_season_id)) ] })
      end

      def copies_within_cap(lines, values, cap_left) = CapFit.copies(lines, values, cap_left)

      def entrust(player_id, quantities, values, settings, now:)
        Game::MoveCopies.call(player_id:, given: quantities, now:)
        ArchiveDeposit.add(player_id, quantities, now)
        Mint.credit(player_id:, amount: quantities.sum { |card_season_id, copies| values.fetch(card_season_id) * copies }, settings_id: settings.id,
          copies: quantities.values.sum)
      end
    end
  end
end
