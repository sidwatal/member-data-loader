class Medication < ApplicationRecord
  include ResolvesMember

  validates :medication, :code, presence: true
end
