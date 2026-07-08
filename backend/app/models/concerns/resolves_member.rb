# Keeps a child row's two member references consistent. Rows from CSV carry an
# external Member ID ("M0000001") and link to that member when one exists —
# otherwise they load as orphans and are claimed when the member arrives.
# Rows created through the API carry a member and copy its external id.
module ResolvesMember
  extend ActiveSupport::Concern

  included do
    belongs_to :member, optional: true

    before_validation :resolve_member
  end

  private

  def resolve_member
    self.member_external_id ||= member&.member_external_id
    self.member ||= Member.find_by(member_external_id: member_external_id)
  end
end
