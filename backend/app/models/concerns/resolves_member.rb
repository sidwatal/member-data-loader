# Resolves an external Member ID ("M0000001") into the actual member
# association. Runs before validation so belongs_to's presence check sees the
# resolved member — an unknown id simply leaves it nil and validation fails.
module ResolvesMember
  extend ActiveSupport::Concern

  included do
    belongs_to :member

    attr_accessor :external_member_id

    before_validation :resolve_member_from_external_id
  end

  private

  def resolve_member_from_external_id
    return if external_member_id.blank?

    self.member = Member.find_by(member_external_id: external_member_id)
  end
end
