class Member < ApplicationRecord
  has_many :conditions
  has_many :medications

  after_save :adopt_children, if: :saved_change_to_member_external_id?

  validates :member_external_id, presence: true,
            format: { with: /\A[A-Za-z0-9]{8}\z/, allow_blank: true,
                      message: "must be exactly 8 alphanumeric characters" }
  validates :first_name, :last_name, :date_of_birth, :address1, :city, presence: true
  validates :gender, presence: true,
            inclusion: { in: %w[M F U], allow_blank: true, message: "must be M, F, or U" }
  validates :language, allow_blank: true,
            inclusion: { in: %w[English Spanish Other], message: "must be English, Spanish, or Other" }
  validates :phone, presence: true,
            format: { with: /\A\d{3}-\d{3}-\d{4}\z/, allow_blank: true,
                      message: "must match xxx-xxx-xxxx" }
  validates :state, presence: true,
            format: { with: /\A[A-Z]{2}\z/, allow_blank: true,
                      message: "must be a 2-letter state abbreviation" }
  validates :zip, presence: true,
            format: { with: /\A\d{5}\z/, allow_blank: true, message: "must be exactly 5 digits" }
  validates :email, allow_blank: true,
            format: { with: URI::MailTo::EMAIL_REGEXP, message: "must be a valid email address" }

  private

  # Children carry the external Member ID so files can load in any order.
  # When this member appears (or a quad-match overwrite changes its id):
  # claim orphaned children holding the id, and re-sync linked children's
  # stored copy. An orphan whose code collides with a linked child is stale
  # duplicate data — the member's own record wins and the orphan is dropped.
  def adopt_children
    [Condition, Medication].each do |model|
      linked = model.where(member_id: id)
      orphans = model.where(member_id: nil, member_external_id: member_external_id)
      orphans.where(code: linked.select(:code)).delete_all
      orphans.update_all(member_id: id)
      linked.where.not(member_external_id: member_external_id)
            .update_all(member_external_id: member_external_id)
    end
  end
end
