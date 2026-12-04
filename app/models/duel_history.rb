class DuelHistory
  Row = Data.define(:token, :outcome, :opponent)

  def initialize(player)
    @player = player
  end

  def record = @record ||= Game::DuelRecord.call(@player)

  def rows
    @rows ||= begin
      results = Game::RecentDuels.call(@player)
      opponents = Accounts::PlayersById.call(results.filter_map(&:opponent_id)).index_by(&:id)
      results.map do |result|
        Row.new(token: result.token, outcome: result.outcome, opponent: opponents[result.opponent_id])
      end
    end
  end
end
