# The exceptional communications staff wrote.
module ExceptionalCommunicationRecords
  def exceptional_communication_count = Accounts::ExceptionalCommunication.count
  def sole_exceptional_communication = Accounts::ExceptionalCommunication.sole
  def create_generated_draft(event: nil) = Accounts::ExceptionalCommunication.create!(text_fr: "Brouillon", text_en: "Draft", generated: true, event:)
  def create_manual_communication = Accounts::ExceptionalCommunication.create!(text_fr: "Manuel", text_en: "Manual")
end
