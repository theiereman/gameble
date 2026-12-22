module Game
  module SharedCustomSets
    def self.call(owner)
      CustomSetStandings.call(owner, shared_only: true)
    end

    def self.find(owner, token)
      return unless token.is_a?(String)

      CustomSetStandings.call(owner, tokens: [ token ], shared_only: true).first
    end
  end
end
