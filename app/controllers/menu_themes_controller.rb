class MenuThemesController < ApplicationController
  include PersonalizationRefusal

  def update
    authorize :menu_theme, :update?
    result = Game::ChooseMenuTheme.new.call(player: current_player, theme: params[:theme].to_s)

    if result.success?
      chosen(result.value!)
    else
      personalization_refused(Game::ChooseMenuTheme.failure_message(result.failure), code: result.failure.to_s)
    end
  end

  private
    def chosen(theme)
      respond_to do |format|
        format.html { refresh_or_redirect_to me_path, status: :see_other }
        format.json { render json: { theme:, announcement: helpers.menu_theme_chosen(theme) } }
      end
    end
end
