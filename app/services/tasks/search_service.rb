# frozen_string_literal: true

module Tasks
  class SearchService
    class InvalidDateRange < StandardError; end

    TASK_STATUSES = %w[
      not_started
      in_progress
      completed
    ].freeze

    PRIORITIES = %w[
      high
      medium
      low
    ].freeze

    def self.call(team:, filters: {})
      new(team:, filters:).call
    end

    def initialize(team:, filters: {})
      @team = team
      @filters = filters.to_h.symbolize_keys
    end

    def call
      apply_filters(searchable_tasks)
    end

    private

    def searchable_tasks
      Task.joins(:project)
          .where(
            projects: {
              team_id: @team.id,
              archived_at: nil
            }
          )
    end

    def apply_filters(tasks)
      tasks = filter_by_keyword(tasks)
      tasks = filter_by_status(tasks)
      tasks = filter_by_assignee(tasks)
      tasks = filter_by_due_date(tasks)
      filter_by_priority(tasks)
    end

    def filter_by_keyword(tasks)
      keyword = @filters[:keyword].to_s.strip
      return tasks if keyword.blank?

      escaped_keyword = ActiveRecord::Base.sanitize_sql_like(keyword)

      tasks.where(
        "tasks.title ILIKE ?",
        "%#{escaped_keyword}%"
      )
    end

    def filter_by_status(tasks)
      status = @filters[:status].to_s
      return tasks if status.blank?

      return tasks.none unless TASK_STATUSES.include?(status)

      tasks.where(status:)
    end

    def filter_by_assignee(tasks)
      assignee_id = @filters[:assignee_id].to_s
      return tasks if assignee_id.blank?

      return tasks.where(assignee_membership_id: nil) if assignee_id == "unassigned"

      return tasks.none unless assignee_id.match?(/\A\d+\z/)

      tasks.where(assignee_membership_id: assignee_id)
    end

    def filter_by_due_date(tasks)
      from = parse_date(@filters[:due_date_from])
      to = parse_date(@filters[:due_date_to])

      if from && to && from > to
        raise InvalidDateRange,
              "期限の開始日は終了日以前の日付を指定してください。"
      end

      tasks = tasks.where(tasks: { due_date: from.. }) if from
      tasks = tasks.where(tasks: { due_date: ..to }) if to

      tasks
    end

    def filter_by_priority(tasks)
      priority = @filters[:priority].to_s
      return tasks if priority.blank?

      return tasks.none unless PRIORITIES.include?(priority)

      tasks.where(priority:)
    end

    def parse_date(value)
      return if value.blank?

      Date.iso8601(value.to_s)
    rescue Date::Error
      raise InvalidDateRange, "期限の日付が正しくありません。"
    end
  end
end
