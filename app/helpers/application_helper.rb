module ApplicationHelper
  def current_team_membership
    @header_team_memberships&.find do |membership|
      membership.team_id == current_user.last_selected_team_id
    end
  end
end
