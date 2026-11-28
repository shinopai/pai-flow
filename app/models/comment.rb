class Comment < ApplicationRecord
  belongs_to :task
  belongs_to :team_membership

  validates :body, presence: true, length: { maximum: 1000 }

  def display_author_name
    return "チーム離脱済み" if team_membership.status == "left"

    team_membership.user.name
  end
end
