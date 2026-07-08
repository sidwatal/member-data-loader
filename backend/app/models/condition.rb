class Condition < ApplicationRecord
  include ResolvesMember

  validates :diagnosis, :code, presence: true
end
