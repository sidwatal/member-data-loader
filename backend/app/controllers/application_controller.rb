class ApplicationController < ActionController::API
  include Pagy::Method

  private

  # Shared response shape for both list endpoints; pagy reads the page from
  # request params.
  def paginate(scope)
    pagy_obj, records = pagy(:offset, scope, limit: 25)
    {
      records: records.as_json,
      meta: { total: pagy_obj.count, page: pagy_obj.page, pages: pagy_obj.pages },
    }
  end
end
