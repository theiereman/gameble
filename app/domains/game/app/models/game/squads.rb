module Game
  module Squads
    MAX_MEMBERS = 5
    SQUAD_CHANGE_COOLDOWN = 1.hour
    NAME_LENGTH = 3..24
    VISIBILITIES = %w[public private].freeze
  end
end
