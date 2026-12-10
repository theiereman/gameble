module Game
  module ProfileAccess
    def self.visible?(viewer, owner, staff_sees_all: true, friends: nil)
      Visibility.visible?(viewer, owner, staff_sees_all:, friends:)
    end

    def self.open_to_friends?(player) = Visibility.open_to_friends?(player)
  end
end
