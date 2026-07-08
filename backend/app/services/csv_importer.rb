class CsvImporter
  # One hash per file type: CSV header -> model attribute. This drives the
  # header check, row parsing, and error naming.
  HEADERS = {
    "members" => {
      "Member ID" => :member_id, "First Name" => :first_name, "Last Name" => :last_name,
      "Date of Birth" => :date_of_birth, "Gender" => :gender, "Language" => :language,
      "Phone" => :phone, "Address 1" => :address1, "Address 2" => :address2,
      "City" => :city, "State" => :state, "Zip" => :zip, "Email" => :email,
    },
    "conditions" => {
      "Member ID" => :member_id, "Diagnosis" => :diagnosis, "Code" => :code, "Active" => :active,
    },
    "medications" => {
      "Member ID" => :member_id, "Medication" => :medication, "Code" => :code,
      "Dosage" => :dosage, "Route" => :route, "Frequency" => :frequency,
    },
  }.freeze

  MODELS = {
    "members" => Member, "conditions" => Condition, "medications" => Medication
  }.freeze

  # Rails' boolean cast treats anything outside its false-list as true —
  # including "no". Truthiness is decided here instead: in this list -> true,
  # anything else (including blank, per the spec) -> false.
  TRUE_VALUES = %w[true t yes y 1].freeze

  attr_reader :loaded

  def initialize(file_type:, file_name:, content:)
    @file_type = file_type
    @file_name = file_name
    # Uploads arrive binary-encoded; forcing UTF-8 makes invalid bytes raise a
    # catchable error inside CSV.parse instead of leaking into responses.
    @content = content.to_s.dup.force_encoding(Encoding::UTF_8)
    @headers = HEADERS.fetch(file_type)
    @model = MODELS.fetch(file_type)
  end

  # Two passes: validate everything first, write only if the whole file is
  # valid ("Validate before writing anything ... Once valid, load").
  # Returns an array of error strings; empty means the file loaded.
  def call
    errors = structural_errors
    errors = row_errors if errors.empty?
    write_rows if errors.empty?
    errors
  end

  private

  def structural_errors
    # skip_blanks: every Excel export ends with a blank line; without this it
    # would reject as a wrong-column-count row.
    rows = CSV.parse(@content, skip_blanks: true)
    header_row, *data = rows
    return ["File is empty"] if header_row.nil?

    given = header_row.map { |h| h.to_s.strip }
    unless given.map(&:downcase) == @headers.keys.map(&:downcase)
      return ["Incorrect headers — expected: #{@headers.keys.join(', ')}; got: #{given.join(', ')}"]
    end
    return ["File has no data rows"] if data.empty?

    @data_rows = data
    # Row numbers are i + 2 (header is row 1) so errors match a text editor.
    data.each_with_index.filter_map do |row, i|
      "Row #{i + 2} has #{row.size} columns; expected #{@headers.size}" if row.size != @headers.size
    end
  rescue CSV::MalformedCSVError, ArgumentError => e
    ["File is not valid CSV: #{e.message}"]
  end

  def row_errors
    @data_rows.each_with_index.flat_map do |row, i|
      row_number = i + 2
      attrs, bad_date = row_attrs(row)

      # Fresh unsaved instances (and no uniqueness validations on the models)
      # so a row that overwrites an existing record can't be falsely flagged.
      record = @model.new(attrs)
      record.validate

      messages = record.errors.filter_map do |error|
        next if bad_date && error.attribute == :date_of_birth
        "Row #{row_number}: #{@headers.key(error.attribute) || 'Record'} #{error.message}"
      end
      # An unparseable date was nil'd in coercion; report what was actually
      # wrong instead of the presence validation's misleading "can't be blank".
      messages << "Row #{row_number}: Date of Birth is not a valid date (YYYY-MM-DD)" if bad_date
      messages
    end
  end

  def write_rows
    ActiveRecord::Base.transaction do
      Upload.create!(file_name: @file_name, file_type: @file_type)
      # Sequential on purpose: a later duplicate row's find_by sees the earlier
      # row's insert in this transaction — "last row wins" falls out of order.
      @data_rows.each do |row|
        attrs, _ = row_attrs(row)
        record = find_existing(attrs) || @model.new
        rekey_children(record.member_id, attrs[:member_id]) if rekey_needed?(record, attrs)
        # Assigns every column including nils — "overwrite" means full replace,
        # so a blank in the new file clears the stored value.
        record.assign_attributes(attrs)
        record.save!
      end
    end
    @loaded = @data_rows.size
  end

  def row_attrs(row)
    attrs = {}
    @headers.values.each_with_index do |attribute, i|
      attrs[attribute] = row[i].to_s.strip.presence
    end
    attrs[:active] = TRUE_VALUES.include?(attrs[:active].to_s.downcase) if @headers.value?(:active)

    bad_date = false
    if @headers.value?(:date_of_birth) && attrs[:date_of_birth]
      begin
        # Never Date.parse: it guesses day-first for slashed dates and would
        # silently corrupt US-format data rather than error.
        attrs[:date_of_birth] = Date.iso8601(attrs[:date_of_birth])
      rescue Date::Error
        attrs[:date_of_birth] = nil
        bad_date = true
      end
    end
    [attrs, bad_date]
  end

  # The spec's dedup, overwrite on match. Members: by Member ID first, else
  # the identity quad — a row matching two different members via the two keys
  # resolves in the ID match's favor. Children: (member_id, code), which makes
  # re-uploading the same file idempotent.
  def find_existing(attrs)
    if @file_type == "members"
      Member.find_by(member_id: attrs[:member_id]) ||
        Member.find_by(attrs.slice(:first_name, :last_name, :date_of_birth, :gender))
    else
      @model.find_by(member_id: attrs[:member_id], code: attrs[:code])
    end
  end

  # An identity-matched overwrite can change a member's ID; conditions and
  # medications are joined by the ID string (no FK), so they must follow or
  # they'd silently detach. Same transaction as the rename.
  def rekey_needed?(record, attrs)
    @file_type == "members" && record.persisted? && record.member_id != attrs[:member_id]
  end

  def rekey_children(old_id, new_id)
    [Condition, Medication].each do |model|
      # Stale re-uploads can leave orphans already keyed (new_id, code); the
      # member's current rows win over them — same newest-data-wins rule as
      # everywhere else.
      moving_codes = model.where(member_id: old_id).select(:code)
      model.where(member_id: new_id, code: moving_codes).delete_all
      model.where(member_id: old_id).update_all(member_id: new_id)
    end
  end
end
