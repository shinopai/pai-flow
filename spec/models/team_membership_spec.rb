require "rails_helper"

RSpec.describe TeamMembership, type: :model do
  describe "validations" do
    it "FactoryBotで有効なTeamMembershipを生成できること" do
      membership = build(:team_membership)

      expect(membership).to be_valid
    end

    it "roleが空の場合は無効であること" do
      membership = build(:team_membership, role: nil)

      expect(membership).not_to be_valid
      expect(membership.errors[:role]).to be_present
    end

    it "roleが許可されていない値の場合は無効であること" do
      membership = build(:team_membership, role: "invalid")

      expect(membership).not_to be_valid
      expect(membership.errors[:role]).to be_present
    end

    it "statusが空の場合は無効であること" do
      membership = build(:team_membership, status: nil)

      expect(membership).not_to be_valid
      expect(membership.errors[:status]).to be_present
    end

    it "statusが許可されていない値の場合は無効であること" do
      membership = build(:team_membership, status: "invalid")

      expect(membership).not_to be_valid
      expect(membership.errors[:status]).to be_present
    end

    it "joined_atが空の場合は無効であること" do
      membership = build(:team_membership, joined_at: nil)

      expect(membership).not_to be_valid
      expect(membership.errors[:joined_at]).to be_present
    end

    it "leftの場合にleft_atが空なら無効であること" do
      membership = build(:team_membership, status: "left", left_at: nil)

      expect(membership).not_to be_valid
      expect(membership.errors[:left_at]).to be_present
    end

    it "activeの場合にleft_atが設定されていると無効であること" do
      membership = build(:team_membership, status: "active", left_at: Time.current)

      expect(membership).not_to be_valid
      expect(membership.errors[:left_at]).to be_present
    end

    it "leftの場合にleft_atが設定されていれば有効であること" do
      membership = build(:team_membership, status: "left", left_at: Time.current)

      expect(membership).to be_valid
    end
  end

  describe "associations" do
    it "Teamに所属すること" do
      team = create(:team)
      membership = create(:team_membership, team:)

      expect(membership.team).to eq(team)
    end

    it "Userに所属すること" do
      user = create(:user)
      membership = create(:team_membership, user:)

      expect(membership.user).to eq(user)
    end

    it "担当Projectを複数保持できること" do
      membership = create(:team_membership)
      projects = create_list(
        :project,
        2,
        team: membership.team,
        assignee_membership: membership
      )

      expect(membership.assigned_projects).to match_array(projects)
    end

    it "担当Taskを複数保持できること" do
      membership = create(:team_membership)
      project = create(:project, team: membership.team)
      tasks = create_list(
        :task,
        2,
        project:,
        assignee_membership: membership
      )

      expect(membership.assigned_tasks).to match_array(tasks)
    end

    it "Commentを複数保持できること" do
      membership = create(:team_membership)
      task = create(:task, project: create(:project, team: membership.team))
      comments = create_list(
        :comment,
        2,
        task:,
        team_membership: membership
      )

      expect(membership.comments).to match_array(comments)
    end
  end

  describe "scopes" do
    it "active scopeで有効な所属のみ取得できること" do
      active_membership = create(:team_membership, status: "active")
      create(:team_membership, status: "left", left_at: Time.current)

      expect(TeamMembership.active).to contain_exactly(active_membership)
    end
  end

  describe "dependent restrictions" do
    it "担当Projectが存在する場合は削除できないこと" do
      membership = create(:team_membership)
      create(
        :project,
        team: membership.team,
        assignee_membership: membership
      )

      expect do
        membership.destroy!
      end.to raise_error(ActiveRecord::DeleteRestrictionError)
    end

    it "担当Taskが存在する場合は削除できないこと" do
      membership = create(:team_membership)
      project = create(:project, team: membership.team)
      create(:task, project:, assignee_membership: membership)

      expect do
        membership.destroy!
      end.to raise_error(ActiveRecord::DeleteRestrictionError)
    end

    it "Commentが存在する場合は削除できないこと" do
      membership = create(:team_membership)
      task = create(:task, project: create(:project, team: membership.team))
      create(:comment, task:, team_membership: membership)

      expect do
        membership.destroy!
      end.to raise_error(ActiveRecord::DeleteRestrictionError)
    end
  end
end
