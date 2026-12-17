module Game
  module SwitchLeftovers
    OpenDuel = Data.define(:token, :state, :mode, :staked)
    OverBudget = Data.define(:own, :game_made) do
      def total = own + game_made
    end

    def self.open_duels
      superseded = [ DuelRules.shooting::VERSION, *DuelRules.turn_versions ] - [ DuelRules.current ]
      duels = Duel.where(rules_version: superseded, state: EndSupersededDuel::ENDINGS.keys).order(:id).to_a
      staked = DuelStake.reserved.where(duel_id: duels.map(&:id)).distinct.pluck(:duel_id).to_set
      duels.map { OpenDuel.new(token: it.token, state: it.state, mode: it.mode, staked: staked.include?(it.id)) }
    end

    def self.seum_gauges = DuelSeum.count

    def self.deck_owners
      Accounts::PlayerDirectory.call.where(deleted_at: nil, id: Deck.select(:player_id)).order(:id).to_a
    end

    def self.over_budget
      own, game_made = deck_owners.flat_map { PlayerDecks.listing(it).select(&:over_budget) }.partition { !it.made_by_game }
      OverBudget.new(own: own.size, game_made: game_made.size)
    end

    def self.stranded_trade_tokens
      under_way = Duel.where(state: DuelClock::LAPSABLE).where.not(trade_id: nil).select(:trade_id)
      Trade.where(status: "duelled", closed_at: nil).where.not(id: under_way).order(:id).pluck(:token)
    end
  end
end
