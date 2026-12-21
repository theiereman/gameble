module Game
  module Squads
    class CheckSquadNameJob < ActiveJob::Base
      queue_as :default

      def perform(squad_token, name_key)
        squad = Squad.find_by(token: squad_token)
        return unless squad && squad.name_key == name_key && RecordNameReview::OPEN_REVIEWS.include?(squad.name_review)

        verdict = Accounts::ScreenName.new.call(name: squad.name).value_or(nil)
        RecordNameReview.new.call(squad_token:, name_key:, result: verdict).value!
      end
    end
  end
end
