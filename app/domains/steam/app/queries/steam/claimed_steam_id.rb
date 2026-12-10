module Steam
  module ClaimedSteamId
    def self.call(auth) = SignInIdentity.steam_id_from(auth)

    def self.failure_key(code) = SignInIdentity.failure_key(code)
  end
end
