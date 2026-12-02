module Game
  module SeumGauges
    Gauge = Data.define(:mine, :theirs)
    EMPTY = Gauge.new(mine: 0, theirs: 0)

    def self.between(player_id, other_ids)
      return {} if other_ids.empty?

      rows = DuelSeum.where(player_id:, opponent_id: other_ids).or(DuelSeum.where(player_id: other_ids, opponent_id: player_id)).to_a
      other_ids.to_h do |id|
        [ id, Gauge.new(mine: notches(rows, player_id, id), theirs: notches(rows, id, player_id)) ]
      end
    end

    def self.notches(rows, player_id, opponent_id) = rows.find { it.player_id == player_id && it.opponent_id == opponent_id }&.notches.to_i

    private_class_method :notches
  end
end
