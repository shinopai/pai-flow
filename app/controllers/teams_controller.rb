# frozen_string_literal: true

class TeamsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_team, only: %i[select show edit update]

  def index
    authorize Team, :index?
    @teams = policy_scope(Team)
    head :ok
  end

  def show
    authorize @team, :show?
    @dashboard_data = Teams::DashboardDataService.call(
      team: @team,
      user: current_user
    )
  end

  def new
    authorize Team, :new?
    @team = Team.new
  end

  def edit
    authorize @team, :edit?
  end

  def create
    authorize Team, :create?
    @team = Team.new(team_params)

    create_team

    redirect_to team_path(@team),
                notice: "チームを作成しました。",
                status: :see_other
  rescue ActiveRecord::RecordInvalid
    @team.errors.add(:base, "チームを作成できませんでした。") if @team.errors.empty?
    render :new, status: :unprocessable_content
  end

  def update
    authorize @team, :update?

    if @team.update(team_params)
      redirect_to team_path(@team),
                  notice: "チーム名を変更しました。",
                  status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def select
    authorize @team, :select?
    current_user.update!(last_selected_team: @team)

    redirect_to team_path(@team)
  end

  private

  def set_team
    @team = Team.find(params.expect(:id))
  end

  def team_params
    params.expect(team: [:name])
  end

  def create_team
    Team.transaction do
      @team.save!
      @team.team_memberships.create!(
        user: current_user,
        role: "owner",
        status: "active",
        joined_at: Time.current
      )
      current_user.update!(last_selected_team: @team)
    end
  end
end
