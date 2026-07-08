class Condition < ApplicationRecord
  validates :member_id, :diagnosis, :code, presence: true
end
