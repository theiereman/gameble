module Accounts
  module PublishedChanges
    def self.for(version) = GithubReleaseChanges.for(version)
  end
end
