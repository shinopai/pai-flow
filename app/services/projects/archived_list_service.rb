# frozen_string_literal: true

module Projects
  class ArchivedListService
    def self.call(team:)
      new(team:).call
    end

    def initialize(team:)
      @team = team
    end

    def call
      @team.projects
           .where.not(archived_at: nil)
           .includes(assignee_membership: :user)
           .order(archived_at: :desc, id: :desc)
    end
  end
end
