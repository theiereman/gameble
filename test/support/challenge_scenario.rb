require_relative "shooting_duels"
require_relative "live_duels"

module ChallengeScenario
  extend ActiveSupport::Concern

  include ShootingDuels
  include LiveDuels

  included do
    setup do
      travel_to Time.zone.now.change(usec: 0)
      @lea = accounts_players(:player)
      @hugo = accounts_players(:moderator)
      shooting_deck(@lea, values: Array.new(8) { |index| [ index + 3, 2 ] }, name: "Lea deck")
      shooting_deck(@hugo, name: "Hugo deck")
      befriend_online(@lea, @hugo)
    end
  end

  def send_challenge(player = @lea, friend = @hugo) = Game::ChallengeFriend.new.call(player:, friend_token: friend.token)
  def challenge = send_challenge.value!

  def answer(operation, duel, player: @hugo, move_number: duel.move_number)
    operation.new.call(player:, token: duel.token, move_number:)
  end
end
