require "test_helper"

class BackOffice::ExceptionalCommunicationsPolicyTest < ActiveSupport::TestCase
  ROLES = %i[visitor player moderator administrator].freeze

  def player_as(role) = role == :visitor ? nil : accounts_players(role)

  %i[index? create? update? publish? withdraw? dismiss?].each do |action|
    test "#{action} is allowed to administrator and denied to the others" do
      ROLES.each do |role|
        assert_equal role == :administrator, BackOffice::ExceptionalCommunicationsPolicy.new(player_as(role), :exceptional_communications).public_send(action), "#{action} for #{role}"
      end
    end
  end
end
