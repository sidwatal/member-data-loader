class AddMemberExternalIdToConditions < ActiveRecord::Migration[8.1]
  def up
    add_column :conditions, :member_external_id, :string
    execute <<~SQL
      UPDATE conditions
      SET member_external_id = (SELECT member_external_id FROM members WHERE members.id = conditions.member_id)
    SQL
    change_column_null :conditions, :member_external_id, false
    change_column_null :conditions, :member_id, true
    remove_index :conditions, [:member_id, :code], unique: true
    add_index :conditions, [:member_external_id, :code], unique: true
    add_index :conditions, :member_id
  end

  def down
    execute "DELETE FROM conditions WHERE member_id IS NULL"
    remove_index :conditions, :member_id
    remove_index :conditions, [:member_external_id, :code], unique: true
    add_index :conditions, [:member_id, :code], unique: true
    change_column_null :conditions, :member_id, false
    remove_column :conditions, :member_external_id
  end
end
