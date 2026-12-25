# frozen_string_literal: true

class TasksController < ApplicationController
  include Tasks::SearchActions

  before_action :authenticate_user!
  before_action :set_team
  # rubocop:disable-next Rails/LexicallyScopedActionFilter
  before_action :set_project, except: %i[search my_tasks]
  before_action :set_task, only: %i[
    show
    update
    destroy
    update_due_date
  ]
  before_action :set_parent_task, only: :create_subtask

  rescue_from ActiveRecord::RecordInvalid, with: :handle_record_invalid

  def index
    authorize @team, :show?
    return if redirect_to_preferred_task_view

    @sort_by = current_user.last_selected_task_sort.presence || "manual"
    @tasks = Tasks::ListService.call(
      project: @project,
      sort_by: @sort_by
    )
  end

  def my_tasks
    authorize @team, :show?

    membership = @team.team_memberships.active.find_by!(user: current_user)

    @tasks = Task.joins(:project)
                 .where(projects: { team_id: @team.id, archived_at: nil })
                 .where(assignee_membership_id: membership.id)
                 .includes(:project, :parent_task)
                 .order(
                   Arel.sql(
                     "CASE " \
                     "WHEN tasks.due_date < CURRENT_DATE " \
                     "AND tasks.status != 'completed' THEN 0 " \
                     "WHEN tasks.due_date IS NULL THEN 2 " \
                     "ELSE 1 END"
                   ),
                   due_date: :asc,
                   id: :asc
                 )
  end

  def kanban
    authorize @team, :show?
    return if redirect_to_preferred_task_view

    tasks = Tasks::ListService.call(
      project: @project,
      sort_by: "manual"
    )

    @tasks = tasks.flat_map do |task|
      [task, *task.subtasks]
    end

    @tasks_by_status = @tasks.group_by(&:status)
  end

  def calendar
    authorize @team, :show?
    return if redirect_to_preferred_task_view

    set_calendar_month
    set_calendar_range

    @calendar_tasks_by_date = Tasks::CalendarService.call(
      project: @project,
      start_date: @calendar_start_date,
      end_date: @calendar_end_date
    )

    @month_has_tasks = @calendar_tasks_by_date.any? do |date, tasks|
      date.between?(
        @month.beginning_of_month,
        @month.end_of_month
      ) && tasks.any?
    end
  end

  def update_due_date
    authorize @task, :update?

    raise ActionController::ParameterMissing, :due_date unless params.key?(:due_date)

    Tasks::UpdateService.call(
      task: @task,
      attributes: { due_date: params[:due_date] }
    )

    render_due_date_response
  end

  def show
    authorize @team, :show?

    @parent_task = @task.parent_task

    set_assignee_memberships if policy(@task).update?
  end

  def new
    @task = @project.tasks.build(
      priority: "medium",
      status: "not_started"
    )

    authorize @task, :create?
    set_assignee_memberships
  end

  def create
    task = @project.tasks.build
    authorize task, :create?

    Tasks::CreateService.call(
      project: @project,
      user: current_user,
      attributes: task_params
    )

    redirect_to team_project_path(@team, @project),
                notice: "タスクを作成しました。"
  end

  def create_subtask
    subtask = @project.tasks.build(parent_task: @parent_task)
    authorize subtask, :create?

    Tasks::CreateService.call(
      project: @project,
      user: current_user,
      parent_task: @parent_task,
      attributes: task_params
    )

    redirect_to team_project_task_path(
      @team,
      @project,
      @parent_task
    ), notice: "サブタスクを作成しました。"
  end

  def update
    authorize @task, :update?

    is_subtask = @task.parent_task_id.present?
    parent_task = @task.parent_task

    Tasks::UpdateService.call(
      task: @task,
      attributes: task_params
    )

    if request.format.json?
      render json: {
        task_id: @task.id,
        status: @task.status
      }, status: :ok
      return
    end

    target_task = parent_task || @task
    notice = is_subtask ? "サブタスクを更新しました。" : "タスクを更新しました。"

    redirect_to team_project_task_path(
      @team,
      @project,
      target_task
    ), notice: notice
  end

  def destroy
    authorize @task, :destroy?

    parent_task = @task.parent_task

    Tasks::DestroyService.call(task: @task)

    if parent_task
      redirect_to team_project_task_path(
        @team,
        @project,
        parent_task
      ), notice: "サブタスクを削除しました。"
    else
      redirect_to team_project_path(@team, @project),
                  notice: "タスクを削除しました。"
    end
  end

  def reorder
    authorize @project, :reorder?

    Tasks::ReorderService.call(
      project: @project,
      task_ids: params[:task_ids],
      parent_task_id: params[:parent_task_id]
    )

    head :no_content
  end

  private

  def redirect_to_preferred_task_view
    return false if turbo_frame_request?

    target_path = case current_user.last_selected_task_view
                  when "kanban"
                    team_project_kanban_path(@team, @project)
                  when "calendar"
                    team_project_calendar_path(@team, @project)
                  else
                    team_project_tasks_path(@team, @project)
                  end

    return false if request.path == target_path

    redirect_to target_path
    true
  end

  def set_calendar_month
    @month = Date.strptime(
      params[:month].presence || Date.current.strftime("%Y-%m"),
      "%Y-%m"
    ).beginning_of_month
  rescue Date::Error, TypeError
    @month = Date.current.beginning_of_month
  end

  def set_calendar_range
    @calendar_start_date = @month.beginning_of_month.beginning_of_week(:sunday)
    @calendar_end_date = @month.end_of_month.end_of_week(:sunday)
  end

  def handle_record_invalid(exception)
    case action_name
    when "reorder", "update_due_date"
      render_validation_errors(exception)
    when "create"
      render_create_errors(exception)
    when "update"
      if request.format.json?
        render_validation_errors(exception)
      else
        render_update_errors(exception)
      end
    else
      redirect_to team_project_path(@team, @project),
                  alert: exception.record.errors.full_messages.to_sentence
    end
  end

  def render_validation_errors(exception)
    render json: {
      errors: exception.record.errors.full_messages
    }, status: :unprocessable_content
  end

  def render_create_errors(exception)
    @task = exception.record
    set_assignee_memberships
    render :new, status: :unprocessable_content
  end

  def render_update_errors(exception)
    @task = exception.record
    @parent_task = @task.parent_task
    set_assignee_memberships
    render :show, status: :unprocessable_content
  end

  def render_due_date_response
    render json: {
      task_id: @task.id,
      due_date: @task.due_date&.iso8601
    }, status: :ok
  end

  def set_team
    @team = Team.find(params.expect(:team_id))
  end

  def set_project
    @project = @team.projects.find(params.expect(:project_id))
  end

  def set_task
    @task = @project.tasks
                    .includes(
                      :parent_task,
                      { assignee_membership: :user },
                      { parent_task: { assignee_membership: :user } },
                      { subtasks: { assignee_membership: :user } }
                    )
                    .find(params.expect(:id))
  end

  def set_parent_task
    @parent_task = @project.tasks
                           .where(parent_task_id: nil)
                           .find(params.expect(:id))
  end

  def set_assignee_memberships
    @assignee_memberships = @team.team_memberships
                                 .active
                                 .where(role: %w[owner member])
                                 .includes(:user)
                                 .order(:id)
  end

  def task_params
    params.expect(
      task: %i[
        title
        description
        due_date
        priority
        status
        assignee_membership_id
      ]
    )
  end
end
