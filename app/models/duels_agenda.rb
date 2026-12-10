class DuelsAgenda
  Entry = Data.define(:token, :move_number, :opponent)
  DeferredEntry = Data.define(:token, :opponent, :state, :due_at, :scores)

  def initialize(player)
    @player = player
  end

  def resume = @resume ||= entry(live_duel_in_progress)

  def received = @received ||= entry(Game::PendingChallenge.received(@player))

  def sent = @sent ||= entry(Game::PendingChallenge.sent(@player))

  def deferred_to_play = deferred.first

  def deferred_waiting = deferred.last

  def to_play_count = [ resume, received ].compact.size + deferred_to_play.size

  def to_play? = to_play_count.positive?

  def waiting_count = [ sent ].compact.size + deferred_waiting.size

  def waiting? = waiting_count.positive?

  private
    def deferred
      @deferred ||= Game::DeferredDuels.for(@player).partition { Game::DeferredDuels.waiting?(it, @player) }.map { |duels| duels.map { deferred_entry(it) } }
    end

    def deferred_entry(duel)
      other = duel.seats.find { it.player_id != @player.id }
      DeferredEntry.new(token: duel.token, opponent: other&.player_id && Accounts::PlayerById.call(other.player_id), state: duel.state, due_at: duel.move_deadline_at,
        scores: (scores_for(duel) if duel.lanes? && duel.state == "active"))
    end

    def scores_for(duel)
      scores = [ duel.challenger_score, duel.opponent_score ]
      duel.seat_of(@player).role == "challenger" ? scores : scores.reverse
    end

    def live_duel_in_progress
      seat = Game::DuelInProgress.call(@player)
      duel = seat&.duel
      duel if duel&.lanes? || duel&.shooting?
    end

    def entry(duel)
      return unless duel

      other = duel.seats.find { it.player_id != @player.id }
      Entry.new(token: duel.token, move_number: duel.move_number, opponent: other&.player_id && Accounts::PlayerById.call(other.player_id))
    end
end
