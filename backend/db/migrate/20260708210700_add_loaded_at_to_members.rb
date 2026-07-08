class AddLoadedAtToMembers < ActiveRecord::Migration[8.1]
  def up
    add_column :members, :loaded_at, :datetime
    execute "UPDATE members SET loaded_at = updated_at"
    change_column_null :members, :loaded_at, false
  end

  def down
    remove_column :members, :loaded_at
  end
end
