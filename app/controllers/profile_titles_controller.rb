class ProfileTitlesController < ApplicationController
  include PersonalizationRefusal

  def update
    authorize :profile_title, :update?
    result = Game::ChooseTitleDisplay.new.call(player: current_player, display: params[:title].to_s)

    if result.success?
      announce(result.value!)
      refresh_or_redirect_to me_path, status: :see_other
    else
      personalization_refused(Game::ChooseTitleDisplay.failure_message(result.failure), code: result.failure.to_s)
    end
  end

  private
    def announce(title)
      flash[:chosen_title] = "yes"
      if title
        flash[:toast_title] = t("profile_titles.chosen.title")
        flash[:notice] = helpers.profile_title_text(title)
      else
        flash[:toast_title] = t("profile_titles.removed.title")
        flash[:notice] = t("profile_titles.removed.text")
      end
    end
end
