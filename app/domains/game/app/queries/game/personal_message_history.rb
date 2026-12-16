module Game
  # The mechanisms a player saw in a span, each with the latest time it was seen.
  module PersonalMessageHistory
    def self.call(player, from:, before:)
      PersonalMessageView.where(player_id: player.id, seen_at: from...before).group(:situation, :register, :mechanism).maximum(:seen_at)
        .transform_keys { |situation, register, mechanism| PersonalMessageChoice::Mechanism.new(situation.to_sym, register.to_sym, mechanism) }
    end
  end
end
