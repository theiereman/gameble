class ProfileNamesController < ApplicationController
  include PersonalizationRefusal

  def update
    authorize :profile_name, :update?
    result = Accounts::ChangePersonaName.new.call(player: current_player, name: params[:name])

    if result.success?
      refresh_or_redirect_to me_path, status: :see_other
    else
      personalization_refused(Accounts::ChangePersonaName.failure_message(result.failure), code: result.failure.to_s)
    end
  end
end
