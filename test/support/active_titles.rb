require_relative "service_grades"

# Makes a player wear a post: a daily bonus claimed today, a grade in a
# service, and that service worn.
module ActiveTitles
  include ServiceGrades

  ACTIVE_TITLE_TEXT = "Junior Archivist".freeze

  def wear_post(player, service: "archives", grade: 2)
    claim_days(player, 1)
    Game::ServiceGrade.insert_all!([ { player_id: player.id, service:, grade: } ])
    Game::PlayerState.upsert({ player_id: player.id, worn_service: service }, unique_by: :player_id)
  end
end
