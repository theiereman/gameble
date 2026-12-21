module Game
  module Squads
    # The three fronts of a war and each member's own counters, read from the duels, capsules and market sales of the war's window.
    module WarFigures
      FRONTS = %i[duels capsules sales].freeze

      MemberFigures = Data.define(:player_id, :duels, :capsules, :sales)
      SideFigures = Data.define(:side, :members) do
        def duels = members.sum(&:duels)
        def capsules = members.sum(&:capsules)
        def sales = members.sum(&:sales)
      end

      def self.for(war)
        window = war.starts_at...war.ends_at
        sides = war.sides.includes(:members).order(:id).to_a
        rosters = sides.to_h { |side| [ side, side.members.map(&:player_id) ] }
        seated = sides.flat_map { |side| side.members.select { it.left_at.nil? }.map(&:player_id) }
        present = Accounts::PlayerDirectory.call.in_good_standing.where(id: seated).pluck(:id)
        counted = present.empty? ? {} : { duels: duels_won(war, present, window), capsules: capsules_opened(present, window), sales: sales_made(rosters, present, window) }

        rosters.map do |side, ids|
          members = (ids & present).sort.map { |id| MemberFigures.new(player_id: id, **FRONTS.index_with { |front| counted.dig(front, id) || 0 }) }
          SideFigures.new(side:, members:)
        end
      end

      def self.duels_won(war, player_ids, window)
        pairs = Duel.where(squad_war_id: war.id, state: "finished", ended_at: window).where.not(mode: "practice").where("game_duels.result <> 'draw'")
          .where("game_duels.ending IS DISTINCT FROM 'removed'")
          .joins("INNER JOIN game_duel_seats winners ON winners.duel_id = game_duels.id AND winners.role = game_duels.result")
          .joins("INNER JOIN game_duel_seats losers ON losers.duel_id = game_duels.id AND losers.role <> game_duels.result")
          .where(winners: { player_id: player_ids }).pluck("winners.player_id", "losers.player_id")
        pairs.group_by(&:itself).filter_map { |(winner, loser), wins| [ winner, [ wins.size, WAR_DUELS_PER_PAIR ].min ] unless loser.nil? || tied?(winner, loser) }
          .each_with_object(Hash.new(0)) { |(winner, count), totals| totals[winner] += count }
      end

      def self.tied?(winner, loser) = MarketPort.tied_accounts(Accounts::PlayerById.call(winner)).include?(loser)

      def self.capsules_opened(player_ids, window) = Pack.where(kind: "regular", player_id: player_ids, opened_at: window).group(:player_id).count

      def self.sales_made(rosters, player_ids, window)
        squadmates = rosters.values.flat_map { |ids| ids.map { [ it, ids ] } }.to_h
        MarketPort.sale_revenue(seller_ids: player_ids, window:, excluded_buyers: squadmates)
      end

      private_class_method :duels_won, :tied?, :capsules_opened, :sales_made
    end
  end
end
