module Accounts
  module PlayersInGoodStanding
    def self.call(ids)
      Player.in_good_standing.where(id: ids).order(:id).to_a
    end
  end
end
