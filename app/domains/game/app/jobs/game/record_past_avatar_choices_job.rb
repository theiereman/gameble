module Game
  class RecordPastAvatarChoicesJob < ActiveJob::Base
    queue_as :default

    def self.players_with_choices
      ids = Rails.configuration.event_store.read.of_type(AvatarChosen).map { it.data.fetch(:player_id) }.uniq
      Accounts::PlayerDirectory.call.where(id: ids, deleted_at: nil, banned_at: nil)
    end

    def perform
      self.class.players_with_choices.find_each do |player|
        RecordPastAvatarChoices.new.call(player:).value!
      rescue StandardError => error
        Rails.error.report(error, context: { player_id: player.id })
      end
    end
  end
end
