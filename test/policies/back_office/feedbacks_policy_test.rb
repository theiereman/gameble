require "test_helper"

class BackOffice::FeedbacksPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  test "index? is allowed to administrator and denied to the others" do
    allowed = %i[administrator]
    ROLES.each do |role|
      assert_equal allowed.include?(role), BackOffice::FeedbacksPolicy.new(player_as(role), :feedbacks).index?, "index? for #{role}"
    end
  end
end
