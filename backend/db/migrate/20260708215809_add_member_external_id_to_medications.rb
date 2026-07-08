class AddMemberExternalIdToMedications < ActiveRecord::Migration[8.1]
  def up
    add_column :medications, :member_external_id, :string
    execute <<~SQL
      UPDATE medications
      SET member_external_id = (SELECT member_external_id FROM members WHERE members.id = medications.member_id)
    SQL
    change_column_null :medications, :member_external_id, false
    change_column_null :medications, :member_id, true
    remove_index :medications, [:member_id, :code], unique: true
    add_index :medications, [:member_external_id, :code], unique: true
    add_index :medications, :member_id
  end

  def down
    execute "DELETE FROM medications WHERE member_id IS NULL"
    remove_index :medications, :member_id
    remove_index :medications, [:member_external_id, :code], unique: true
    add_index :medications, [:member_id, :code], unique: true
    change_column_null :medications, :member_id, false
    remove_column :medications, :member_external_id
  end
end
