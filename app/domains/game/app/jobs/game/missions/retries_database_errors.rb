module Game
  module Missions
    module RetriesDatabaseErrors
      extend ActiveSupport::Concern

      PASSING_ERRORS = [
        ActiveRecord::TransactionRollbackError, ActiveRecord::LockWaitTimeout,
        ActiveRecord::QueryAborted, ActiveRecord::ConnectionNotEstablished
      ].freeze

      included { retry_on(*PASSING_ERRORS, wait: :polynomially_longer, attempts: 5) }
    end
  end
end
