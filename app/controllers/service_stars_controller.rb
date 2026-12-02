class ServiceStarsController < ApplicationController
  include PublicRead

  layout -> { turbo_frame_request? ? false : "sheet" }

  def show
    authorize :page, :show?
    @owner = Accounts::PlayerByToken.call(params[:token])
    @star = Game::ServiceStar.for(@owner, current_player)
    return if @star

    if turbo_frame_request?
      render "service_stars/unavailable", status: :not_found
    else
      render "public_profiles/unavailable", status: :not_found, layout: "application"
    end
  end
end
