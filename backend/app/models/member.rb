class Member < ApplicationRecord
  has_many :conditions
  has_many :medications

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
end
