module NativeSignIn
  STATE = /[A-Za-z0-9_-]{32,128}/
  PATH = %r{\A/(?:#{I18n.available_locales.join("|")})/native/sign-in/#{STATE.source}\z}
  CALLBACK = "gameble://sign-in".freeze
  LIFETIME = 2.minutes
  PURPOSE = :native_sign_in

  class << self
    def path?(path)
      path.is_a?(String) && PATH.match?(path)
    end

    def callback_url(player, state:)
      "#{CALLBACK}?#{{ ticket: ticket(player, state:) }.to_query}"
    end

    def ticket(player, state:)
      verifier.generate({ "player" => player.token, "state" => state, "nonce" => SecureRandom.urlsafe_base64(24) }, expires_in: LIFETIME, purpose: PURPOSE)
    end

    # Answers the player once per ticket: it writes, so it is never called on a GET.
    def redeem(ticket, state:)
      return nil unless ticket.is_a?(String) && state.is_a?(String) && state.match?(/\A#{STATE.source}\z/)

      data = verifier.verified(ticket, purpose: PURPOSE)
      return nil unless data.is_a?(Hash) && data["state"].is_a?(String) && ActiveSupport::SecurityUtils.secure_compare(data["state"], state)

      return nil if Accounts::SpendSignInTicket.new.call(nonce: data["nonce"], expires_at: LIFETIME.from_now).failure?

      Accounts::PlayerByToken.call(data["player"])
    end

    private

    def verifier
      Rails.application.message_verifier(PURPOSE)
    end
  end
end
