module DuelPushNotice
  EVENTS = [ Game::DuelChallengeSent, Game::DuelChallengeAccepted, Game::DuelTurnRevealed, Game::DuelTurnReminded,
    Game::DuelChallengeLapsed, Game::DuelFinished ].freeze

  class << self
    def call(event)
      PushNotices::BATCH.add(notices(event))
    end

    def removed(aftermath)
      PushNotices::BATCH.add(aftermath.endings.flat_map { ending_notices(it) })
    end

    def notices(event)
      duel = Game::DuelsById.call([ event.data[:duel_id] ]).first
      return [] unless duel&.deferred?

      seats = duel.seats.sort_by(&:role).index_by(&:role)
      case event
      when Game::DuelChallengeSent then to(seats, "opponent", "duel_received")
      when Game::DuelChallengeAccepted then to(seats, "challenger", "duel_accepted")
      when Game::DuelTurnRevealed then seats.keys.flat_map { to(seats, it, "duel_your_turn") }
      when Game::DuelTurnReminded then Game::DeferredDuels.awaited_roles(duel).flat_map { to(seats, it, "duel_reminder") }
      when Game::DuelChallengeLapsed then to(seats, "challenger", "duel_lapsed")
      when Game::DuelFinished then seats.keys.flat_map { to(seats, it, "duel_finished") }
      end
    end

    private

    def ending_notices(ending)
      duel = Game::DuelsById.call([ ending.duel_id ]).first
      return [] unless duel&.deferred?

      case ending.kind
      when :lapsed then pushes(ending.challenger_id, ending.opponent_id, "duel_lapsed")
      when :finished then pushes(ending.challenger_id, ending.opponent_id, "duel_finished") + pushes(ending.opponent_id, ending.challenger_id, "duel_finished")
      else []
      end
    end

    def pushes(player_id, actor_id, kind) = player_id && actor_id ? [ { player_id:, actor_id:, kind: } ] : []

    def to(seats, role, kind)
      player_id = seats.fetch(role).player_id
      actor_id = seats.fetch(role == "challenger" ? "opponent" : "challenger").player_id
      player_id && actor_id ? [ { player_id:, actor_id:, kind: } ] : []
    end
  end
end
