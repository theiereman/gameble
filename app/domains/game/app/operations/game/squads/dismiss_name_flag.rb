module Game
  module Squads
    class DismissNameFlag < DecideNameFlag
      DECIDABLE = %w[flagged unchecked confirmed clear].freeze

      private

      def outcome = "clear"
      def event = SquadNameDismissed
    end
  end
end
