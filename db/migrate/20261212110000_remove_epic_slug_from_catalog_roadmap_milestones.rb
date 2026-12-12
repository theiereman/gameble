class RemoveEpicSlugFromCatalogRoadmapMilestones < ActiveRecord::Migration[8.1]
  def change
    safety_assured { remove_column :catalog_roadmap_milestones, :epic_slug, :string }
  end
end
