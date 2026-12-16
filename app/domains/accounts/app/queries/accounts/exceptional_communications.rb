module Accounts
  module ExceptionalCommunications
    def self.newest_first
      ExceptionalCommunication.newest_first.to_a
    end

    def self.by_token(token)
      ExceptionalCommunication.find_by(token: token.to_s)
    end

    # The most recently activated of those showing at this time; a tie goes to the latest created.
    def self.active_at(time)
      ExceptionalCommunication.published.to_a
        .filter_map { |communication| (activation = communication.activation_at(time)) && [ activation, communication ] }
        .max_by { |activation, communication| [ activation, communication.id ] }
        &.last
    end
  end
end
