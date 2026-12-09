# frozen_string_literal: true

class MembershipsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_team

  rescue_from ActiveRecord::RecordInvalid, with: :handle_record_invalid

  def index
    authorize @team, :show?

    @memberships = @team.team_memberships
                        .active
                        .includes(:user)
                        .order(:joined_at)
  end

  def history
    authorize @team, :show?

    @memberships = @team.team_memberships
                        .where(status: "left")
                        .includes(:user)
                        .order(left_at: :desc)
  end

  def update
    authorize @team, :update?

    membership = @team.team_memberships.active.find(params.expect(:id))
    return head :unprocessable_content unless update_membership_role(membership)

    redirect_to team_members_path(@team), notice: "メンバーの役割を変更しました。"
  end

  def transfer_ownership
    authorize @team, :update?

    current_owner = @team.team_memberships.active.find_by!(user: current_user)
    new_owner = @team.team_memberships.find(ownership_params[:membership_id])

    Teams::TransferOwnershipService.call(
      team: @team,
      current_owner: current_owner,
      new_owner: new_owner
    )

    redirect_to team_members_path(@team), notice: "Owner権限を移譲しました。"
  end

  def destroy
    authorize @team, :show?

    membership = @team.team_memberships.active.find_by!(user: current_user)
    Teams::LeaveService.call(team_membership: membership)

    redirect_after_leaving
  end

  private

  def update_membership_role(membership)
    attributes = member_params

    return false if membership.user_id == current_user.id
    return false if membership.role == "owner"
    return false unless %w[member guest].include?(attributes[:role])

    membership.update(attributes)
  end

  def redirect_after_leaving
    next_team = next_active_team

    current_user.update!(last_selected_team: next_team)

    redirect_to(
      next_team ? team_path(next_team) : new_team_path,
      notice: leave_notice(next_team)
    )
  end

  def next_active_team
    current_user.team_memberships
                .active
                .includes(:team)
                .order(:joined_at)
                .first
                &.team
  end

  def leave_notice(next_team)
    return "チームから退出しました。" if next_team

    "チームから退出しました。新しいチームを作成できます。"
  end

  def handle_record_invalid(exception)
    redirect_to team_members_path(@team),
                alert: exception.record.errors.full_messages.to_sentence
  end

  def set_team
    @team = Team.find(params.expect(:team_id))
  end

  def member_params
    params.expect(member: [:role])
  end

  def ownership_params
    params.expect(ownership: [:membership_id])
  end
end
