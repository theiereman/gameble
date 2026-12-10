require "support/singleton_stub"

# Builds what GitHub and Claude answer about a release, and stands in for the two calls.
module ReleaseNoteStubs
  include SingletonStub

  def release_changes(**attributes) = Accounts::ReleaseChanges.new(**attributes)
  def condensed_changes(changes, answer) = Accounts::CondensedChanges.new(changes, answer)

  def stubbing_release_changes(replacement, &) = stub_singleton(Accounts::GithubReleaseChanges, :for, replacement, &)
  def stubbing_condense(replacement, &) = stub_singleton(Accounts::ClaudeWriter, :condense, replacement, &)
  def stubbing_translate(replacement, &) = stub_singleton(Accounts::ClaudeWriter, :translate, replacement, &)
end
