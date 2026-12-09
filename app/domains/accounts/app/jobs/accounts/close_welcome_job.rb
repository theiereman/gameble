module Accounts
  class CloseWelcomeJob < ActiveJob::Base
    queue_as :default

    def perform(*) = nil
  end
end
