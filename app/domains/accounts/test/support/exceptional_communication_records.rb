# The exceptional communications staff wrote.
module ExceptionalCommunicationRecords
  def exceptional_communication_count = Accounts::ExceptionalCommunication.count
  def sole_exceptional_communication = Accounts::ExceptionalCommunication.sole
end
