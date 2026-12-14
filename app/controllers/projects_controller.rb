# frozen_string_literal: true

class ProjectsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_team
  before_action :set_project, only: %i[show edit update archive restore destroy]

  rescue_from ActiveRecord::RecordInvalid, with: :handle_record_invalid

  def index
    authorize @team, :show?

    @search_conditions = project_search_params
    set_search_assignee_memberships

    projects = Projects::ListService.call(
      team: @team,
      filters: @search_conditions
    )

    @total_count = projects.count
    @current_page = normalized_page
    @per_page = Projects::ListService::PER_PAGE
    @total_pages = (@total_count.to_f / @per_page).ceil

    @projects = projects
                .limit(@per_page)
                .offset((@current_page - 1) * @per_page)
  rescue Projects::ListService::InvalidDateRange => e
    @search_error = e.message
    @projects = @team.projects.none
    @total_count = 0
    @current_page = 1
    @per_page = Projects::ListService::PER_PAGE
    @total_pages = 0

    render :index, status: :unprocessable_content
  end

  def archived
    authorize @team, :show?

    projects = Projects::ArchivedListService.call(team: @team)

    @total_count = projects.count
    @current_page = normalized_page
    @per_page = Projects::ListService::PER_PAGE
    @total_pages = (@total_count.to_f / @per_page).ceil

    @archived_projects = projects
                         .limit(@per_page)
                         .offset((@current_page - 1) * @per_page)
  end

  def new
    @project = @team.projects.build
    authorize @project, :create?
  end

  def create
    project = @team.projects.build
    authorize project, :create?

    @project = Projects::CreateService.call(
      team: @team,
      user: current_user,
      **project_params
    )

    redirect_to team_project_path(@team, @project),
                notice: "プロジェクトを作成しました。"
  end

  def show
    authorize @team, :show?

    @tasks = @project.tasks
                     .where(parent_task_id: nil)
                     .includes(
                       { assignee_membership: :user },
                       { subtasks: { assignee_membership: :user } }
                     )
                     .order(:position, :id)
  end

  def edit
    authorize @project, :update?
    set_assignee_memberships
  end

  def update
    authorize @project, :update?

    Projects::UpdateService.call(
      project: @project,
      attributes: project_update_params
    )

    redirect_to team_project_path(@team, @project),
                notice: "プロジェクトを更新しました。"
  end

  def archive
    authorize @project, :archive?

    Projects::ArchiveService.call(project: @project)

    redirect_to team_path(@team),
                notice: "プロジェクトをアーカイブしました。"
  end

  def restore
    authorize @project, :restore?

    Projects::RestoreService.call(project: @project)

    redirect_to team_project_path(@team, @project),
                notice: "プロジェクトを復元しました。"
  end

  def destroy
    authorize @project, :destroy?

    Projects::DestroyService.call(project: @project)

    redirect_to team_path(@team),
                notice: "プロジェクトを削除しました。"
  end

  private

  def handle_record_invalid(exception)
    @project = exception.record

    if action_name == "create"
      render :new, status: :unprocessable_content
    else
      set_assignee_memberships
      render :edit, status: :unprocessable_content
    end
  end

  def set_team
    @team = Team.find(params.expect(:team_id))
  end

  def set_project
    @project = @team.projects.find(params.expect(:id))
  end

  def set_assignee_memberships
    @assignee_memberships = @team.team_memberships
                                 .active
                                 .where(role: %w[owner member])
                                 .includes(:user)
                                 .order(:id)
  end

  def set_search_assignee_memberships
    @assignee_memberships = @team.team_memberships
                                 .active
                                 .where(role: %w[owner member])
                                 .includes(:user)
                                 .order(:id)
  end

  def project_params
    params.expect(
      project: %i[name description due_date]
    ).to_h.symbolize_keys
  end

  def project_update_params
    params.expect(
      project: %i[
        name
        description
        due_date
        status
        assignee_membership_id
      ]
    ).to_h.symbolize_keys
  end

  def project_search_params
    params.permit(
      :keyword,
      :status,
      :assignee_id,
      :due_date_from,
      :due_date_to,
      :sort
    ).to_h.symbolize_keys
  end

  def normalized_page
    page = params[:page].to_s
    return 1 unless page.match?(/\A\d+\z/)

    [page.to_i, 1].max
  end
end
