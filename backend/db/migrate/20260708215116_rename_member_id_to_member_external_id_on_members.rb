class RenameMemberIdToMemberExternalIdOnMembers < ActiveRecord::Migration[8.1]
  def change
    rename_column :members, :member_id, :member_external_id
  end
end
