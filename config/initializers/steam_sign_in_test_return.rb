if Rails.env.test?
  # OmniAuth's mock sends a browser to the callback by GET; Steam's real return is relabelled POST by rack-openid.
  class MockSteamReturnAsPost
    CALLBACK = "/auth/steam/callback".freeze

    def initialize(app) = @app = app

    def call(env)
      env["REQUEST_METHOD"] = "POST" if OmniAuth.config.test_mode && env["REQUEST_METHOD"] == "GET" && env["PATH_INFO"] == CALLBACK
      @app.call(env)
    end
  end
  # After Rack::Attack, which throttles the callback as the GET it is on the wire.
  Rails.application.config.middleware.insert_before OmniAuth::Builder, MockSteamReturnAsPost
  Rails.application.config.middleware.move_before MockSteamReturnAsPost, Rack::Attack
end
