module Game
  module Squads
    module NameRules
      LENGTH = NAME_LENGTH

      def self.refusal(name)
        length = name.to_s.strip.length
        return :too_short if length < LENGTH.min

        :too_long if length > LENGTH.max
      end
    end
  end
end
