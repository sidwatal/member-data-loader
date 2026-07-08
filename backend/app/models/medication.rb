class Medication < ApplicationRecord
  validates :member_id, :medication, :code, presence: true
end
