# frozen_string_literal: true

module Tasks
  class SearchResultService
    PER_PAGE = 20

    def self.call(team:, filters: {}, page: nil)
      tasks = SearchService.call(
        team: team,
        filters: filters
      )

      tasks.includes(
        :project,
        :parent_task,
        assignee_membership: :user
      ).page(page).per(PER_PAGE)
    end

    def self.empty_page(page: nil)
      Task.none.page(page).per(PER_PAGE)
    end
  end
end
