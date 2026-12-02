class DuelsAgenda
  Entry = Data.define(:token, :move_number, :opponent)

  def initialize(player)
    @player = player
  end

  def resume = @resume ||= entry(live_duel_in_progress)

  def received = @received ||= entry(Game::PendingChallenge.received(@player))

  def sent = @sent ||= entry(Game::PendingChallenge.sent(@player))

  def to_play = [ resume, received ].compact

  def to_play_count = to_play.size

  private
    def live_duel_in_progress
      seat = Game::DuelInProgress.call(@player)
      seat&.duel if seat&.duel&.rules_version == Game::DuelRules::V2::VERSION
    end

    def entry(duel)
      return unless duel

      other = duel.seats.find { it.player_id != @player.id }
      Entry.new(token: duel.token, move_number: duel.move_number, opponent: other&.player_id && Accounts::PlayerById.call(other.player_id))
    end
end
