module Accounts
  module ActingStaff
    def self.call(player) = Player.acting_staff?(player)
  end
end
