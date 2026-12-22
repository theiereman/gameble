module Game
  module SharedCustomSets
    def self.call(owner)
      CustomSetStandings.call(owner, shared_only: true)
    end

    def self.find(owner, token)
      return unless token.is_a?(String)

      CustomSetStandings.call(owner, tokens: [ token ], shared_only: true).first
    end

    def self.seen_by(viewer, owner, token)
      CustomSetStandings.measured(viewer, CustomSet.shared.where(player_id: owner.id, token:)).first if token.is_a?(String)
    end

    def self.owner_of(viewer, token)
      owner_id = visible_to(viewer).where.not(player_id: viewer.id).where(token:).pick(:player_id)
      Accounts::PlayerById.call(owner_id) if owner_id
    end

    def self.visible_to(viewer)
      owners = Accounts::PlayerDirectory.call.in_good_standing
      seen = owners.where(visibility: "public").or(owners.where(visibility: "friends_only", id: Connections.scope(viewer))).or(owners.where(id: viewer.id))
      CustomSet.shared.where(player_id: seen.select(:id))
    end
  end
end
