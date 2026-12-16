module Game
  module Squads
    # What the war screen, the Pont's panel and the squad page's counters show: both sides of a war, each roster with its counters, and the three fronts.
    module WarBoard
      FRONTS = %i[duels capsules fees].freeze

      Member = Data.define(:player, :leader, :figures) do
        def leader? = leader
      end

      Side = Data.define(:squad, :members, :figures)

      Front = Data.define(:kind, :ours, :theirs) do
        def state = ours <=> theirs

        def won? = state.positive?

        def lost? = state.negative?

        def tied? = state.zero?

        def share = ours + theirs == 0 ? 50 : (ours * 100.0 / (ours + theirs)).round
      end

      Board = Data.define(:war, :settling, :ours, :theirs, :fronts) do
        def settling? = settling

        def fronts_won = fronts.count(&:won?)

        def fronts_lost = fronts.count(&:lost?)

        def front(kind) = fronts.find { it.kind == kind }

        def tiebreak = (%i[capsules fees].find { !front(it).tied? } if fronts_won == fronts_lost)

        def figures_of(player_id) = ours.members.find { it.player.id == player_id }&.figures
      end

      Panel = Data.define(:state, :squad, :board, :reason)

      def self.for(squad, now: Time.current)
        current = CurrentWar.for(squad, now:)
        return unless current

        sides = WarFigures.for(current.war).index_by { it.side.squad_id }
        players = Accounts::PlayerDirectory.call.where(id: sides.values.flat_map { it.members.map(&:player_id) }).index_by(&:id)
        ours, theirs = [ squad, current.opponent ].map { side(it, sides.fetch(it.id), players) }
        fronts = FRONTS.map { |kind| Front.new(kind:, ours: ours.figures.public_send(kind), theirs: theirs.figures.public_send(kind)) }
        Board.new(war: current.war, settling: current.settling?, ours:, theirs:, fronts:)
      end

      def self.panel_for(player)
        squad = SquadMembership.squad_of(player)
        return Panel.new(state: :no_squad, squad: nil, board: nil, reason: nil) unless squad

        board = self.for(squad)
        return Panel.new(state: :war, squad:, board:, reason: nil) if board

        Panel.new(state: :unpaired, squad:, board: nil, reason: CurrentWar.sat_out_reason(squad) || :odd)
      end

      # The squad page's members with this war's counters: the roster's own figures, zero for a member who joined after the pairing or in a week without a war.
      def self.member_rows(rows, board)
        rows.map do |row|
          figures = board&.figures_of(row.player.id) || WarFigures::MemberFigures.new(player_id: row.player.id, duels: 0, capsules: 0, fees: 0)
          Member.new(player: row.player, leader: row.leader?, figures:)
        end
      end

      def self.side(squad, figures, players)
        members = figures.members.filter_map { |member| (player = players[member.player_id]) && Member.new(player:, leader: player.id == squad.leader_id, figures: member) }
        Side.new(squad:, members: members.sort_by { [ it.leader ? 0 : 1, it.player.id ] }, figures:)
      end
      private_class_method :side
    end
  end
end
