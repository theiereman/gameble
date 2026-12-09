module Accounts
  module Relations
    def self.players = Player.all

    def self.player?(object) = object.is_a?(Player)
  end
end
