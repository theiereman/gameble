module Accounts
  class SeeReleaseNoteJob < ActiveJob::Base
    queue_as :default

    def perform(*) = nil
  end
end
