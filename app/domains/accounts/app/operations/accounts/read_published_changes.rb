module Accounts
  class ReadPublishedChanges < ApplicationOperation
    def call(version:)
      changes = GithubReleaseChanges.for(version)
      step(changes ? Success(changes) : Failure(:changes_unavailable))
    end
  end
end
