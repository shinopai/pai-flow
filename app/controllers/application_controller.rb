# frozen_string_literal: true

class ApplicationController < ActionController::Base
  include Pundit::Authorization

  layout :layout_by_resource

  before_action :configure_permitted_parameters, if: :devise_controller?
  before_action :set_header_team_memberships, if: :user_signed_in?

  rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for mailer templates
  stale_when_importmap_changes

  protected

  def layout_by_resource
    devise_controller? ? "devise" : "application"
  end

  def configure_permitted_parameters
    devise_parameter_sanitizer.permit(:sign_up, keys: [:name])
  end

  def after_sign_in_path_for(resource)
    active_memberships =
      resource.team_memberships.active
              .includes(:team)
              .order(:team_id)

    selected_membership =
      active_memberships.find_by(team_id: resource.last_selected_team_id) if
        resource.last_selected_team_id.present?

    membership = selected_membership || active_memberships.first

    if resource.last_selected_team_id != membership&.team_id
      resource.update!(last_selected_team: membership&.team)
    end

    membership ? team_path(membership.team) : invitations_path
  end

  def after_sign_out_path_for(_resource_or_scope)
    new_user_session_path
  end

  def user_not_authorized
    head :forbidden
  end

  private

  def set_header_team_memberships
    @header_team_memberships =
      current_user.team_memberships.active
                  .includes(:team)
                  .order(:team_id)
  end
end
