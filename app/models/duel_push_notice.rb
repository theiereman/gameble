module DuelPushNotice
  EVENTS = [ Game::DuelChallengeSent, Game::DuelChallengeAccepted, Game::DuelStakeAccepted, Game::DuelShotPlayed, Game::DuelShotReminded,
    Game::DuelChallengeLapsed, Game::DuelFinished ].freeze

  class << self
    def call(event)
      PushNotices::BATCH.add(notices(event))
    end

    def notices(event)
      duel = Game::DuelsById.call([ event.data[:duel_id] ]).first
      return [] unless duel&.deferred?

      seats = duel.seats.index_by(&:role)
      case event
      when Game::DuelChallengeSent then to(seats, "opponent", "duel_received")
      when Game::DuelChallengeAccepted, Game::DuelStakeAccepted then to(seats, "challenger", "duel_accepted")
      when Game::DuelShotPlayed then to(seats, duel.shooter, "duel_your_shot")
      when Game::DuelShotReminded then to(seats, duel.shooter, "duel_reminder")
      when Game::DuelChallengeLapsed then to(seats, "challenger", "duel_lapsed")
      when Game::DuelFinished then seats.keys.flat_map { to(seats, it, "duel_finished") }
      end
    end

    private

    def to(seats, role, kind)
      player_id = seats.fetch(role).player_id
      actor_id = seats.fetch(role == "challenger" ? "opponent" : "challenger").player_id
      player_id && actor_id ? [ { player_id:, actor_id:, kind: } ] : []
    end
  end
end
