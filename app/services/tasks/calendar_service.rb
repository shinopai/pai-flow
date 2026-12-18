# frozen_string_literal: true

module Tasks
  class CalendarService
    def self.call(project:, start_date:, end_date:)
      new(
        project:,
        start_date:,
        end_date:
      ).call
    end

    def initialize(project:, start_date:, end_date:)
      @project = project
      @start_date = start_date
      @end_date = end_date
    end

    def call
      calendar_tasks.group_by(&:due_date)
    end

    private

    def calendar_tasks
      tasks = Tasks::ListService.call(
        project: @project,
        sort_by: "manual"
      )

      flattened_tasks = tasks.flat_map do |task|
        [task, *task.subtasks]
      end

      flattened_tasks.select do |task|
        due_date_in_range?(task)
      end
    end

    def due_date_in_range?(task)
      task.due_date.present? &&
        task.due_date.between?(@start_date, @end_date)
    end
  end
end
