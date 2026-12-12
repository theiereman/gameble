require_relative "../../app/domains/game/test/support/service_grades"

module ActiveTitles
  include ServiceGrades

  ACTIVE_TITLE_TEXT = "Junior Archivist".freeze

  def wear_post(player, service: "archives", grade: 2)
    claim_bonus_days(player, 1)
    give_grade!(player, service, grade)
    wear_service!(player, service)
  end
end
