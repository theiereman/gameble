# The war's duels as the war screen lists them, the viewer's squad on the left of each.
class WarDuelRows
  Row = Data.define(:token, :played, :outcome, :ours, :theirs, :score, :opponent_score, :lanes) do
    def played? = played
    def readable? = played || lanes
  end

  def initialize(duels, viewer:, our_ids:)
    @duels = duels
    @viewer = viewer
    @our_ids = our_ids
  end

  def rows
    players = Accounts::PlayersById.call(@duels.flat_map { it.seats.filter_map(&:player_id) }).index_by(&:id)
    @duels.map { row(it, players) }
  end

  private
    def row(duel, players)
      ours, theirs = duel.seats.sort_by { @our_ids.include?(it.player_id) ? 0 : 1 }
      Row.new(token: duel.token, played: [ ours, theirs ].any? { it.player_id == @viewer.id }, outcome: outcome(duel.result, ours.role),
        ours: players[ours.player_id], theirs: players[theirs.player_id],
        score: duel[:"#{ours.role}_score"], opponent_score: duel[:"#{theirs.role}_score"], lanes: duel.lanes?)
    end

    def outcome(result, role)
      return :draw if result == "draw"

      result == role ? :win : :loss
    end
end
