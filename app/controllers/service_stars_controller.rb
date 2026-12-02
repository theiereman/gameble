class ServiceStarsController < ApplicationController
  include PublicRead

  layout -> { turbo_frame_request? ? false : "sheet" }

  def show
    authorize :page, :show?
    @owner = Accounts::PlayerByToken.call(params[:token])
    @star = Game::ServiceStar.for(@owner, current_player)
    render "public_profiles/unavailable", status: :not_found, layout: "application" unless @star
  end
end
