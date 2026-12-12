module Game
  module CustomSetByToken
    def self.call(token)
      return nil unless token.is_a?(String) && token.present?

      CustomSet.find_by(token:)
    end

    def self.authored_by?(record, player) = record.is_a?(CustomSet) && record.player_id == player.id
  end
end
