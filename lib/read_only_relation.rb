module ReadOnlyRelation
  WRITERS = %i[
    new build create create! find_or_create_by find_or_create_by! find_or_initialize_by create_or_find_by create_or_find_by!
    update update! update_all update_counters touch_all
    delete delete_all delete_by destroy destroy_all destroy_by
    insert insert! insert_all insert_all! upsert upsert_all
  ].freeze

  WRITERS.each do |writer|
    define_method(writer) { |*, **, &| raise ActiveRecord::ReadOnlyRecord, "#{writer} on a relation another domain exposes for reading" }
  end

  def self.of(relation) = relation.readonly.extending(self)
end
