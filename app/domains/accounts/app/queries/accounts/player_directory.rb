module Accounts
  module PlayerDirectory
    def self.call = ReadOnlyRelation.of(Player.all)
  end
end
