module Game
  module Squads
    module SquadSteps
      private

      def lock_open_player(player)
        locked = Accounts::PlayerDirectory.call.lock("FOR SHARE").find_by(id: player.id)
        return Failure(:player_required) if locked.nil? || locked.removed?

        ProfileAccess.open_to_friends?(locked) ? Success(locked) : Failure(:profile_private)
      end

      def lock_squad(token)
        squad = token.is_a?(String) ? Squad.lock.find_by(token:) : nil
        squad ? Success(squad) : Failure(:squad_not_found)
      end

      def lock_state(player)
        PlayerState.insert({ player_id: player.id }, unique_by: :player_id)
        PlayerState.lock.find_by!(player_id: player.id)
      end

      def free_of_squad(player)
        SquadMember.exists?(player_id: player.id) ? Failure(:already_in_squad) : Success()
      end

      def cooled_down(state)
        changed_at = state.squad_changed_at
        changed_at && changed_at > SQUAD_CHANGE_COOLDOWN.ago ? Failure(:squad_cooldown) : Success()
      end

      def mark_changed(state) = state.update_columns(squad_changed_at: Time.current, updated_at: Time.current)

      def seat(squad, player)
        SquadMember.create!(squad:, player_id: player.id, joined_at: Time.current)
      end

      def member_ids(squad) = SquadMember.where(squad_id: squad.id).order(:id).pluck(:player_id)
    end
  end
end
