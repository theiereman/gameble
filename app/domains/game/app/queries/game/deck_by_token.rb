module Game
  module DeckByToken
    def self.call(token)
      return nil unless token.is_a?(String) && token.present?

      Deck.find_by(token:)
    end

    def self.owned_by?(record, player) = record.is_a?(Deck) && record.player_id == player.id
  end
end
