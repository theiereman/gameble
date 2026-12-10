# The announcements players are shown.
module AnnouncementRecords
  def shown_announcement_messages = Accounts::Announcement.where(shown: true).pluck(:message_en)

  def announcement_count = Accounts::Announcement.count
end
