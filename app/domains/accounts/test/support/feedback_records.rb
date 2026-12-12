# Feedback players sent.
module FeedbackRecords
  def feedback_count = Accounts::Feedback.count
end
