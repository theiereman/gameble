module Accounts
  module ActingStaff
    def self.call(player)
      player.is_a?(Player) && player.persisted? && player.staff? && !player.removed?
    end
  end
end
