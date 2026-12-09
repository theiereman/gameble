module Game
  # The copies a duel's loser staked and the winner took, for the duels of trades settled in a period: [loser_id, winner_id, copies].
  module SettledStakeTransfers
    SQL = <<~SQL.squish.freeze
      SELECT loser.player_id, winner.player_id, SUM(stake.quantity)
      FROM game_duels duel
      JOIN game_trades trade ON trade.id = duel.trade_id AND trade.status = 'duelled' AND trade.closed_at BETWEEN :since AND :until
      JOIN game_duel_seats winner ON winner.duel_id = duel.id AND winner.role = duel.result
      JOIN game_duel_seats loser ON loser.duel_id = duel.id AND loser.role <> duel.result
      JOIN game_duel_stakes stake ON stake.duel_id = duel.id AND stake.side = loser.role
      WHERE duel.state = 'finished' AND duel.result <> 'draw' AND winner.player_id IS NOT NULL AND loser.player_id IS NOT NULL
      GROUP BY duel.id, loser.player_id, winner.player_id
    SQL

    def self.call(period)
      sql = Trade.sanitize_sql_array([ SQL, { since: period.begin, until: period.end } ])
      Trade.connection.select_rows(sql)
    end
  end
end
