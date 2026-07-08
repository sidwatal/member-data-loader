class Condition < ApplicationRecord
  include ResolvesMember

  validates :member_external_id, :diagnosis, :code, presence: true
end
