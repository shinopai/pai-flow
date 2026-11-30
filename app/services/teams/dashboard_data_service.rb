# frozen_string_literal: true

module Teams
  class DashboardDataService
    TASK_LIMIT = 10
    PROJECT_LIMIT = 10
    UPCOMING_DAYS = 7

    def self.call(team:, user:)
      new(team:, user:).call
    end

    def initialize(team:, user:)
      @team = team
      @user = user
    end

    def call
      membership = @team.team_memberships.active.find_by!(user: @user)

      {
        tasks: dashboard_tasks(membership),
        projects: dashboard_projects
      }
    end

    private

    def dashboard_tasks(membership)
      assigned_tasks(membership)
        .where(due_date: ..upcoming_deadline)
        .includes(:project, :parent_task)
        .order(due_date: :asc)
        .limit(TASK_LIMIT)
    end

    def assigned_tasks(membership)
      Task.joins(:project)
          .where(projects: { team_id: @team.id, archived_at: nil })
          .where(assignee_membership_id: membership.id)
          .where.not(status: "completed")
    end

    def upcoming_deadline
      Date.current + UPCOMING_DAYS
    end

    def dashboard_projects
      @team.projects
           .where(archived_at: nil)
           .where.not(status: "完了")
           .includes(assignee_membership: :user)
           .order(updated_at: :desc)
           .limit(PROJECT_LIMIT)
    end
  end
end
