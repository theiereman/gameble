# The season duel ranking as a screen shows it: the top of the ladder with each player, and where the viewer stands.
class SeasonLadder
  Entry = Data.define(:row, :player)

  def initialize(viewer)
    @viewer = viewer
  end

  def season = Game::SeasonDuels.season

  def starting = Game::SeasonDuels.starting_rating

  def entries
    @entries ||= begin
      rows = Game::SeasonRanking.top
      players = Accounts::PlayersById.call(rows.map(&:player_id)).index_by(&:id)
      rows.filter_map { |row| players[row.player_id]&.then { Entry.new(row:, player: it) } }
    end
  end

  def mine = @mine ||= Game::SeasonRanking.of(@viewer)

  def listed? = entries.any? { it.player == @viewer }
end
