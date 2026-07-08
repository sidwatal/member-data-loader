class CsvImporter
  # One hash per file type: CSV header -> model attribute. This drives the
  # header check, row parsing, and error naming.
  HEADERS = {
    "members" => {
      "Member ID" => :member_external_id, "First Name" => :first_name, "Last Name" => :last_name,
      "Date of Birth" => :date_of_birth, "Gender" => :gender, "Language" => :language,
      "Phone" => :phone, "Address 1" => :address1, "Address 2" => :address2,
      "City" => :city, "State" => :state, "Zip" => :zip, "Email" => :email,
    },
    "conditions" => {
      "Member ID" => :external_member_id, "Diagnosis" => :diagnosis, "Code" => :code, "Active" => :active,
    },
    "medications" => {
      "Member ID" => :external_member_id, "Medication" => :medication, "Code" => :code,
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
    # Excel's "CSV UTF-8" export prepends a BOM, which would make the first
    # header silently unmatchable — strip it.
    @content = content.to_s.dup.force_encoding(Encoding::UTF_8).delete_prefix("\uFEFF")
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
    rows = CSV.parse(@content)
    header_row, *data = rows
    return ["File is empty"] if header_row.nil?

    given = header_row.map { |h| h.to_s.strip }
    unless given.map(&:downcase) == @headers.keys.map(&:downcase)
      return ["Incorrect headers — expected: #{@headers.keys.join(', ')}; got: #{given.join(', ')}"]
    end

    # Pair each data row with its physical line number (header = row 1) so
    # error messages match what a text editor shows; blank lines (an Excel
    # export artifact) are skipped but still counted. Both later passes
    # iterate these pairs.
    @data_rows = data.each_with_index.filter_map { |row, i| [row, i + 2] unless row.empty? }
    return ["File has no data rows"] if @data_rows.empty?

    @data_rows.filter_map do |row, number|
      "Row #{number} has #{row.size} columns; expected #{@headers.size}" if row.size != @headers.size
    end
  rescue CSV::MalformedCSVError, ArgumentError => e
    ["File is not valid CSV: #{e.message}"]
  end

  def row_errors
    @data_rows.flat_map do |row, row_number|
      attrs, bad_date = row_attrs(row)

      # Fresh unsaved instances (and no uniqueness validations on the models)
      # so a row that overwrites an existing record can't be falsely flagged.
      record = @model.new(attrs)
      record.validate

      messages = record.errors.filter_map do |error|
        next if bad_date && error.attribute == :date_of_birth
        # The concern left member nil: name the external id, not "Member must exist".
        next member_error_message(row_number, record) if error.attribute == :member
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
      @data_rows.each do |row, _row_number|
        attrs, _ = row_attrs(row)
        record = find_existing(attrs) || @model.new
        # Assigns every column including nils — "overwrite" means full replace,
        # so a blank in the new file clears the stored value.
        record.assign_attributes(attrs)
        # Date Loaded tracks loads only (manual edits bump updated_at instead);
        # the changed? guard keeps idempotent re-uploads from moving it.
        if @file_type == "members" && (record.new_record? || record.changed?)
          record.loaded_at = Time.current
        end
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

  def member_error_message(row_number, record)
    external_id = record.external_member_id
    if external_id.blank?
      "Row #{row_number}: Member ID can't be blank"
    else
      "Row #{row_number}: Member ID #{external_id} does not match any existing member"
    end
  end

  # The spec's dedup, overwrite on match. Members: by Member ID first, else
  # the identity quad — a row matching two different members via the two keys
  # resolves in the ID match's favor. Children: (member, code), which makes
  # re-uploading the same file idempotent. Member resolution itself lives in
  # the ResolvesMember concern and runs when records validate/save.
  def find_existing(attrs)
    if @file_type == "members"
      Member.find_by(member_external_id: attrs[:member_external_id]) ||
        Member.find_by(attrs.slice(:first_name, :last_name, :date_of_birth, :gender))
    else
      member = Member.find_by(member_external_id: attrs[:external_member_id])
      @model.find_by(member: member, code: attrs[:code])
    end
  end
end
