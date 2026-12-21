if Rails.env.development? && (codespace = ENV["CODESPACE_NAME"].presence)
  forwarded_host = "#{codespace}-3000.#{ENV.fetch("GITHUB_CODESPACES_PORT_FORWARDING_DOMAIN")}"
  Rails.application.config.hosts << forwarded_host
  Rails.application.config.action_cable.allowed_request_origins = [ "https://#{forwarded_host}" ]
  # The Codespaces proxy rewrites the Origin header to localhost.
  ActiveSupport.on_load(:action_controller_base) { self.forgery_protection_origin_check = false }
end
