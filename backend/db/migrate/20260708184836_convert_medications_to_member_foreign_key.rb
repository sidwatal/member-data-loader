class ConvertMedicationsToMemberForeignKey < ActiveRecord::Migration[8.1]
  def up
    remove_index :medications, [:member_id, :code], unique: true
    remove_column :medications, :member_id
    add_reference :medications, :member, null: false, foreign_key: true, index: false
    add_index :medications, [:member_id, :code], unique: true
  end

  def down
    remove_index :medications, [:member_id, :code], unique: true
    remove_reference :medications, :member, foreign_key: true
    add_column :medications, :member_id, :string, null: false
    add_index :medications, [:member_id, :code], unique: true
  end
end
