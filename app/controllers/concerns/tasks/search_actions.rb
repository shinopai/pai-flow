# frozen_string_literal: true

module Tasks
  module SearchActions
    extend ActiveSupport::Concern

    included do
      rescue_from Tasks::SearchService::InvalidDateRange,
                  with: :handle_search_date_error
    end

    def search
      authorize @team, :show?

      @search_conditions = search_params
      @tasks = Tasks::SearchResultService.call(
        team: @team,
        filters: @search_conditions,
        page: params[:page]
      )

      head :ok
    end

    private

    def search_params
      params.permit(
        :keyword,
        :status,
        :assignee_id,
        :due_date_from,
        :due_date_to,
        :priority
      ).to_h.symbolize_keys
    end

    def handle_search_date_error(exception)
      @search_error = exception.message
      @tasks = Tasks::SearchResultService.empty_page(page: params[:page])

      head :unprocessable_content
    end
  end
end
