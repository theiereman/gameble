module Game
  class PurgePersonalMessageViews < ApplicationOperation
    def call(now: Time.current, limit: 1000)
      ids = PersonalMessageView.where(seen_at: ...(now - PersonalMessageView::RETAINED_FOR)).limit(limit).pluck(:id)
      PersonalMessageView.where(id: ids).delete_all
    end
  end
end
