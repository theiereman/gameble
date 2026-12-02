module ProfileTitlesHelper
  def profile_title_text(title)
    return t("titles.#{title.service}.#{title.grade}") if title.is_a?(Game::WornTitle::Post)

    t("profile_titles.title", rank: t("profile_titles.ranks.#{title.rank}"), set: SetLabel.for(title))
  end

  def post_after_de(post)
    t(post.match?(/\A[aeiouyàâéèêëîïôûh]/i) ? "profile_titles.after_de.elided" : "profile_titles.after_de.plain", post:)
  end

  def active_title_tag(title, class_name: nil)
    tag.span(profile_title_text(title), class: class_names("profile-title", class_name)) if title
  end
end
