# No test reaches Steam: outside production the Web API key is read from
# config/steam_api.key, which may hold the author's real key.
module SteamNetworkBlock
  # The client answers from an empty set of Faraday test stubs unless a test
  # stubs it (SteamApiStubs, which restores this on unstub); an unstubbed call raises.
  def self.install
    Steam::WebApi.adapter = [ :test, Faraday::Adapter::Test::Stubs.new ]
  end
end
