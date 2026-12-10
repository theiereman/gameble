module Accounts
  module PlayerKind
    def self.player?(object) = object.is_a?(Player)
  end
end
