# The announcements players are shown, and their bounds.
module AnnouncementRecords
  def shown_announcement_messages = Accounts::Announcement.where(shown: true).pluck(:message_en)
  def announcement_count = Accounts::Announcement.count
  def announcement_message_limit = Accounts::Announcement::MESSAGE_LENGTH
  def sole_announcement = Accounts::Announcement.sole
  def show_announcement!(message_en:, message_fr:) = Accounts::Announcement.create!(message_en:, message_fr:, shown: true)
  def announcement_dismissal_count = Accounts::AnnouncementDismissal.count
end
