module Game
  module Squads
    class RenameSquad < Operation
      include SquadSteps

      def call(player:, name:)
        player = step require_player(player)
        name = stripped_name(name)
        step valid_name(name)

        transaction do
          squad = step led_squad(player)
          key = NameKey.of(name)
          step not_the_refused_name(squad, key)
          step free_name(squad, key)
          step within_daily_limit(squad)
          step rename(squad, name, key)
          step publish(SquadRenamed.new(data: { squad_token: squad.token, name_key: key, player_ids: member_ids(squad) }), stream_name: stream_name(player.id))
          squad
        end
      end

      private

      def not_the_refused_name(squad, key)
        squad.name_review == "confirmed" && squad.name_key == key ? Failure(:squad_name_hidden) : Success()
      end

      def free_name(squad, key) = Squad.live.where(name_key: key).where.not(id: squad.id).exists? ? Failure(:squad_name_taken) : Success()

      def within_daily_limit(squad)
        today = Time.current.utc.to_date
        squad.renamed_on == today && squad.renames_today >= RENAMES_PER_DAY ? Failure(:squad_rename_limit) : Success()
      end

      def rename(squad, name, key)
        today = Time.current.utc.to_date
        renames = squad.renamed_on == today ? squad.renames_today + 1 : 1
        Squad.transaction(requires_new: true) do
          squad.update!(name:, name_key: key, name_review: "pending", name_review_at: Time.current, renamed_on: today, renames_today: renames)
        end
        Success()
      rescue ActiveRecord::RecordNotUnique
        Failure(:squad_name_taken)
      end
    end
  end
end
