require_relative "../../app/domains/catalog/test/support/set_reads"
require_relative "holdings"

# Helpers of the request tests of the library, the public profile and the
# card detail: giving a player copies, reading a set's members, and counting
# a request's queries. The including test signs in with SteamSignIn.
module LibraryRequests
  include Holdings
  include SetReads

  # The test connection's query cache survives between integration requests:
  # it is cleared first, so every query of the request is counted.
  def assert_request_queries(count, &request)
    ActiveRecord::Base.connection.clear_query_cache
    assert_queries_count(count, &request)
  end
end
