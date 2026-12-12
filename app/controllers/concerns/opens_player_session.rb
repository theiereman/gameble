module OpensPlayerSession
  extend ActiveSupport::Concern

  CLERK_SESSION_COOKIE = "__session".freeze
  ORIGIN_PATH = %r{\A/(?:#{I18n.available_locales.join("|")})(?:/[^\\\s]*)?\z}
  INVITE_PATH = %r{\A/(?:#{I18n.available_locales.join("|")})/invite/[1-9A-HJ-NP-Za-km-z]{24}\z}

  private
    def carry_visitor_motion_switch(player)
      return player unless cookies[ApplicationController::MOTION_COOKIE] == ApplicationController::FORCED_MOTIONS.key(true)

      Accounts::UpdateSettings.new.call(player:, reduced_motion: true).value_or(player)
    end

    def open_session_for(player)
      player = carry_visitor_motion_switch(player)
      forget_push_device
      reset_session
      session[:player_id] = player.id
      share_one_authenticity_token_with_pages_loaded_side_by_side
      player
    end

    def share_one_authenticity_token_with_pages_loaded_side_by_side
      form_authenticity_token
    end

    def safe_origin_path(origin)
      permitted_origin(origin)&.split(/[?#]/, 2)&.first
    end

    def permitted_origin(origin)
      origin if origin.is_a?(String) && ORIGIN_PATH.match?(origin.split(/[?#]/, 2).first)
    end

    def invite_target(origin)
      origin if origin && INVITE_PATH.match?(origin)
    end

    def redirect_signed_in(player, origin)
      if (invite = invite_target(origin))
        redirect_to invite, notice: t("sessions.create.welcome"), status: :see_other
      else
        redirect_to origin || home_path, notice: (t("sessions.create.welcome") unless player.welcome_pending), flash: { signed_in: true }, status: :see_other
      end
    end

    def clerk_session_token
      cookies[CLERK_SESSION_COOKIE].to_s
    end
end
