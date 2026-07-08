FactoryBot.define do
  factory :member do
    sequence(:member_external_id) { |n| format("T%07d", n) }
    first_name { Faker::Name.first_name }
    last_name { Faker::Name.last_name }
    date_of_birth { Faker::Date.birthday(min_age: 18, max_age: 85) }
    gender { %w[M F U].sample }
    language { [nil, "English", "Spanish", "Other"].sample }
    # Strict xxx-xxx-xxxx format; 555 keeps numbers fictional.
    phone { "555-#{rand(100..999)}-#{format('%04d', rand(10_000))}" }
    address1 { Faker::Address.street_address }
    address2 { [nil, Faker::Address.secondary_address].sample }
    city { Faker::Address.city }
    state { Faker::Address.state_abbr }
    zip { format("%05d", rand(500..99_999)) }
    email { Faker::Internet.email }
    loaded_at { Time.current }
  end

  factory :condition do
    member
    member_external_id { member&.member_external_id }
    diagnosis { "Type 2 diabetes mellitus" }
    sequence(:code) { |n| "E11.#{n}" }
    active { false }
  end

  factory :medication do
    member
    member_external_id { member&.member_external_id }
    medication { "Metformin" }
    sequence(:code) { |n| format("0093-1048-%02d", n % 100) }
  end

  factory :upload do
    sequence(:file_name) { |n| "file-#{n}.csv" }
    file_type { "members" }
  end
end
