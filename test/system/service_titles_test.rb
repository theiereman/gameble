require "application_system_test_case"
require_relative "../support/service_grades"

# A member graded by the nightly job wears the post on their public profile.
class ServiceTitlesTest < ApplicationSystemTestCase
  include ServiceGrades

  test "a visitor reads the junior archivist's post on a French public profile after the job runs" do
    member = accounts_players(:player)
    member.update_columns(persona_name: "Léa")
    claim_days(member, 14)
    complete_sets(member, 1)

    Game::GradeMembersJob.perform_now
    visit brother_path(locale: :fr, token: member.token)

    assert_selector ".profile-band .profile-title", text: "Archiviste junior"
  end
end
