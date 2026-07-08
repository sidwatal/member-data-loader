class Medication < ApplicationRecord
  include ResolvesMember

  validates :member_external_id, :medication, :code, presence: true
end
