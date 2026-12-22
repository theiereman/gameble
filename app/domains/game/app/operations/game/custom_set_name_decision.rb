module Game
  class CustomSetNameDecision < ApplicationOperation
    def call(staff:, token:, name:)
      step staff_member(staff)

      transaction do
        custom_set = step locked_set(token)
        step unchanged(custom_set, name)
        decide(custom_set)
        step Accounts::HandleReports.new.call(subject_kind: "custom_set_name", subject_token: custom_set.token)
        data = { player_id: custom_set.player_id, custom_set_id: custom_set.id }
        step publish(event.new(data:), stream_name: Operation.stream_name(staff.id))
        custom_set
      end
    end

    private

    def staff_member(staff)
      Accounts::PlayerKind.player?(staff) && staff.persisted? && staff.staff? && !staff.removed? ? Success() : Failure(:staff_required)
    end

    def locked_set(token)
      custom_set = CustomSet.custom.lock.find_by(token:) if token.is_a?(String)
      custom_set ? Success(custom_set) : Failure(:custom_set_not_found)
    end

    def unchanged(custom_set, name) = custom_set.name == name ? Success() : Failure(:name_changed)
  end
end
