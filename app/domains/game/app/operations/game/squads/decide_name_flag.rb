module Game
  module Squads
    # What staff decide about a squad name they saw: kept hidden or shown. The name key they saw must still be the squad's.
    class DecideNameFlag < ApplicationOperation
      include SquadSteps

      def call(staff:, squad_token:, name_key:)
        step staff_member(staff)

        transaction do
          squad = step lock_squad(squad_token)
          step unchanged(squad, name_key)
          step reviewable(squad)
          squad.update!(name_review: outcome)
          step Accounts::HandleReports.new.call(subject_kind: "squad_name", subject_token: squad.token)
          step publish(event.new(data: { squad_token: squad.token, name_key:, player_ids: [ squad.leader_id ] }), stream_name: Operation.stream_name(staff.id))
          squad
        end
      end

      private

      def staff_member(staff)
        Accounts::PlayerKind.player?(staff) && staff.persisted? && staff.staff? && !staff.removed? ? Success() : Failure(:staff_required)
      end

      def unchanged(squad, name_key) = squad.name_key == name_key ? Success() : Failure(:name_changed)

      def reviewable(squad) = self.class::DECIDABLE.include?(squad.name_review) && !squad.dissolved? ? Success() : Failure(:name_not_reviewable)
    end
  end
end
