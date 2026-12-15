# frozen_string_literal: true

module Tasks
  class ListService
    PRIORITY_ORDER = {
      "high" => 0,
      "medium" => 1,
      "low" => 2
    }.freeze

    STATUS_ORDER = {
      "not_started" => 0,
      "in_progress" => 1,
      "completed" => 2
    }.freeze

    def self.call(project:, sort_by: nil)
      new(project:, sort_by:).call
    end

    def initialize(project:, sort_by:)
      @project = project
      @sort_by = sort_by.presence || "manual"
    end

    def call
      tasks = load_tasks
      attach_subtasks(tasks)
      tasks
    end

    private

    def load_tasks
      Tasks::SortService.call(
        project: @project,
        sort_by: @sort_by
      ).includes(assignee_membership: :user).to_a
    end

    def attach_subtasks(tasks)
      subtasks_by_parent = load_subtasks(tasks)

      tasks.each do |task|
        sorted_subtasks = sort_records(
          subtasks_by_parent.fetch(task.id, [])
        )
        task.association(:subtasks).target = sorted_subtasks
        task.association(:subtasks).loaded!
      end
    end

    def load_subtasks(tasks)
      return {} if tasks.empty?

      Task.where(parent_task_id: tasks.map(&:id))
          .includes(assignee_membership: :user)
          .group_by(&:parent_task_id)
    end

    def sort_records(records)
      records.sort_by do |task|
        [sort_key(task), task.position, task.id]
      end
    end

    def sort_key(task)
      case @sort_by
      when "due_date" then due_date_sort_key(task)
      when "priority" then priority_sort_key(task)
      when "status" then status_sort_key(task)
      when "created_at" then created_at_sort_key(task)
      else [0]
      end
    end

    def due_date_sort_key(task)
      [
        task.due_date.nil? ? 1 : 0,
        task.due_date || Date.new(9999, 12, 31)
      ]
    end

    def priority_sort_key(task)
      [PRIORITY_ORDER.fetch(task.priority, 3)]
    end

    def status_sort_key(task)
      [STATUS_ORDER.fetch(task.status, 3)]
    end

    def created_at_sort_key(task)
      [-task.created_at.to_f]
    end
  end
end
