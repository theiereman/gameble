module Game
  module Squads
    # The one place a squad's name is rendered: a name that is refused or not yet cleared shows as a neutral placeholder to everyone but the leader.
    module DisplayName
      def self.for(squad, viewer)
        return squad.name unless hidden?(squad) && viewer&.id != squad.leader_id

        I18n.t("squads.hidden_name", serial: squad.serial)
      end

      def self.hidden?(squad) = HIDDEN_NAME_REVIEWS.include?(squad.name_review)

      def self.refused?(squad) = REFUSED_NAME_REVIEWS.include?(squad.name_review)
    end
  end
end
