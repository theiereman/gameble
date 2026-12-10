module Game
  class Operation < ApplicationOperation
    include TierPublishing

    def self.method_added(name)
      if name == :call && self != Game::Operation
        # dry-operation prepends a (*args, **kwargs) wrapper that a redefinition would otherwise resolve to.
        method = instance_method(:call)
        method = method.super_method while method && method.owner != self
        unless method&.parameters&.include?([ :keyreq, :player ])
          raise ArgumentError, "#{self.name || "A Game operation"}#call must take a required player: keyword"
        end
      end

      super
    end

    def self.failure_message(code, **values) = super(code, budget: DeckBuilder.budget, **values)

    def self.stream_name(player_id)
      player_id ? "Game::Player$#{player_id}" : "Game::Archives"
    end

    private

    def stream_name(player_id)
      Operation.stream_name(player_id)
    end

    def require_player(player)
      if Accounts::PlayerKind.player?(player) && player.persisted? && !player.banned? && !player.deleted?
        Success(player)
      else
        Failure(:player_required)
      end
    end

    def require_account(player)
      Accounts::PlayerKind.player?(player) && player.persisted? ? Success(player) : Failure(:player_required)
    end

    def lock_bank(player)
      BankLock.acquire(player.id)
      Accounts::PlayerDirectory.call.where(id: player.id).where.not(deleted_at: nil).exists? ? Failure(:player_required) : Success()
    end
  end
end
