# frozen_string_literal: true

class CommentsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_team
  before_action :set_project
  before_action :set_task
  before_action :set_comment, only: %i[update destroy]

  rescue_from ActiveRecord::RecordInvalid, with: :handle_record_invalid

  def create
    @comment = Comment.new(task: @task)
    authorize @comment, :create?

    Comments::CreateService.call(
      task: @task,
      user: current_user,
      attributes: comment_params
    )

    redirect_to team_project_task_path(@team, @project, @task),
                notice: "コメントを投稿しました。"
  end

  def update
    authorize @comment, :update?

    Comments::UpdateService.call(
      comment: @comment,
      user: current_user,
      attributes: comment_params
    )

    redirect_to team_project_task_path(@team, @project, @task),
                notice: "コメントを更新しました。"
  end

  def destroy
    authorize @comment, :destroy?

    Comments::DestroyService.call(
      comment: @comment,
      user: current_user
    )

    redirect_to team_project_task_path(@team, @project, @task),
                notice: "コメントを削除しました。"
  end

  private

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
                    .find(params.expect(:task_id))
  end

  def set_comment
    @comment = @task.comments.find(params.expect(:id))
  end

  def comment_params
    params.expect(comment: [:body])
  end

  def handle_record_invalid(exception)
    case action_name
    when "create"
      @new_comment = exception.record
    when "update"
      @editing_comment = exception.record
    else
      redirect_to team_project_task_path(@team, @project, @task),
                  alert: exception.record.errors.full_messages.to_sentence
      return
    end

    prepare_task_show
    render "tasks/show", status: :unprocessable_content
  end

  def prepare_task_show
    @parent_task = @task.parent_task

    return unless policy(@task).update?

    @assignee_memberships = @team.team_memberships
                                 .active
                                 .where(role: %w[owner member])
                                 .includes(:user)
                                 .order(:id)
  end
end
