module Game
  module Squads
    class ConfirmNameFlag < DecideNameFlag
      DECIDABLE = %w[flagged unchecked clear].freeze

      private

      def outcome = "confirmed"
      def event = SquadNameConfirmed
    end
  end
end
