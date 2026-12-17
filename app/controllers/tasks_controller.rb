# frozen_string_literal: true

class TasksController < ApplicationController
  include Tasks::SearchActions

  before_action :authenticate_user!
  before_action :set_team
  # rubocop:disable-next Rails/LexicallyScopedActionFilter
  before_action :set_project, except: :search
  before_action :set_task, only: %i[show update destroy]
  before_action :set_parent_task, only: :create_subtask

  rescue_from ActiveRecord::RecordInvalid, with: :handle_record_invalid

  def index
    authorize @team, :show?

    @sort_by = current_user.last_selected_task_sort.presence || "manual"
    @tasks = Tasks::ListService.call(
      project: @project,
      sort_by: @sort_by
    )
  end

  def kanban
    authorize @team, :show?

    tasks = Tasks::ListService.call(
      project: @project,
      sort_by: "manual"
    )

    @tasks = tasks.flat_map do |task|
      [task, *task.subtasks]
    end

    @tasks_by_status = @tasks.group_by(&:status)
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

  def handle_record_invalid(exception)
    if action_name == "reorder"
      render json: {
        errors: exception.record.errors.full_messages
      }, status: :unprocessable_content
    elsif action_name == "create"
      @task = exception.record
      set_assignee_memberships
      render :new, status: :unprocessable_content
    elsif action_name == "update"
      @task = exception.record
      @parent_task = @task.parent_task
      set_assignee_memberships
      render :show, status: :unprocessable_content
    else
      redirect_to team_project_path(@team, @project),
                  alert: exception.record.errors.full_messages.to_sentence
    end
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
