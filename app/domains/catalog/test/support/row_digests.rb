# One digest per row of tables, to tell that nothing was written.
module RowDigests
  private

  def digests_of(*models) = models.map { |model| model.order(:id).pluck(Arel.sql("md5(#{model.table_name}::text)")) }
end
