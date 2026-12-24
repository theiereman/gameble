module Game
  module SwitchLeftovers
    def self.open_duels
      superseded = DuelRules.turn_versions - [ DuelRules.current ]
      Duel.where(rules_version: superseded, state: EndSupersededDuel::ENDINGS.keys).order(:id).to_a
    end
  end
end
