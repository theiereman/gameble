module ProfileTitlesHelper
  def profile_title_text(title)
    case title
    when Game::WornTitle::Staff then t("titles.staff.#{title.role}")
    when Game::WornTitle::Seat then t("titles.#{title.service}.seat")
    else t("titles.#{title.service}.#{title.grade}")
    end
  end

  def post_after_de(post)
    t(post.match?(/\A[aeiouyàâéèêëîïôûh]/i) ? "profile_titles.after_de.elided" : "profile_titles.after_de.plain", post:)
  end

  def service_star_link_attributes(label) = bottom_sheet_page_link(ServiceStarsHelper::SERVICE_STAR_SHEET_ID, label:)

  def active_title_tag(title, class_name: nil, star: nil)
    return unless title

    classes = class_names("profile-title", class_name, "profile-title--seat": title.is_a?(Game::WornTitle::Seat))
    return tag.span(profile_title_text(title), class: classes) unless star

    text = profile_title_text(title)
    link_to text, brother_services_path(token: star.token), class: class_names(classes, "profile-title--link"),
      **service_star_link_attributes(t("service_stars.open", title: text, name: public_profile_title(star)))
  end
end
