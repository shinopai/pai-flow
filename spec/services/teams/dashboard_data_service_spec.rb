# frozen_string_literal: true

require "rails_helper"

RSpec.describe Teams::DashboardDataService do
  describe ".call" do
    let(:user) { create(:user) }
    let(:team) { create(:team) }
    let(:membership) do
      create(:team_membership, team: team, user: user)
    end
    let(:project) { create(:project, team: team, created_by: user) }

    subject(:result) do
      described_class.call(team: team, user: user)
    end

    before { membership }

    context "タスクの取得" do
      it "期限条件を満たす未完了タスクとサブタスクを取得する" do
        overdue = create(
          :task,
          project: project,
          assignee_membership: membership,
          due_date: Date.current - 2.days
        )
        today = create(
          :task,
          project: project,
          assignee_membership: membership,
          due_date: Date.current
        )
        upcoming = create(
          :task,
          project: project,
          assignee_membership: membership,
          due_date: Date.current + 7.days
        )

        expect(result[:tasks]).to contain_exactly(overdue, today, upcoming)
      end

      it "期限なし・完了済み・8日以降のタスクを除外する" do
        create(
          :task,
          project: project,
          assignee_membership: membership
        )
        create(
          :task,
          project: project,
          assignee_membership: membership,
          status: "completed",
          due_date: Date.current
        )
        create(
          :task,
          project: project,
          assignee_membership: membership,
          due_date: Date.current + 8.days
        )

        expect(result[:tasks]).to be_empty
      end

      it "他のチームやアーカイブ済みプロジェクトのタスクを除外する" do
        create(
          :task,
          project: other_project,
          assignee_membership: other_membership,
          due_date: Date.current
        )
        create(
          :task,
          project: archived_project,
          assignee_membership: membership,
          due_date: Date.current
        )

        expect(result[:tasks]).to be_empty
      end

      it "期限の昇順で最大10件取得する" do
        tasks = 11.times.map do |index|
          create(
            :task,
            project: project,
            assignee_membership: membership,
            due_date: Date.current - index.days
          )
        end

        expect(result[:tasks].to_a).to eq(tasks.last(10).reverse)
      end

      it "プロジェクトと親タスクをEager Loadingする" do
        parent = create(:task, project: project, created_by: user)
        subtask = create(
          :task,
          project: project,
          created_by: user,
          assignee_membership: membership,
          parent_task: parent,
          due_date: Date.current
        )

        task = result[:tasks].find(subtask.id)

        expect(task.association(:project)).to be_loaded
        expect(task.association(:parent_task)).to be_loaded
      end
    end

    context "プロジェクトの取得" do
      it "完了・アーカイブ済みを除外し更新日時の降順で最大10件取得する" do
        projects = create_projects_with_different_update_times

        create(:project, team: team, created_by: user, status: "完了")
        create(
          :project,
          team: team,
          created_by: user,
          archived_at: Time.current
        )

        expect(result[:projects].to_a).to eq(projects.first(10))
      end

      it "担当者のメンバーシップとユーザーをEager Loadingする" do
        project.update!(assignee_membership: membership)

        record = result[:projects].find(project.id)

        expect(record.association(:assignee_membership)).to be_loaded
        expect(record.assignee_membership.association(:user)).to be_loaded
      end
    end

    def create_projects_with_different_update_times
      11.times.map do |index|
        record = create(:project, team: team, created_by: user)
        record.update!(updated_at: index.days.ago)
        record
      end
    end

    let(:other_team) { create(:team) }
    let(:other_membership) do
      create(:team_membership, team: other_team, user: user)
    end
    let(:other_project) do
      create(:project, team: other_team, created_by: user)
    end
    let(:archived_project) do
      create(
        :project,
        team: team,
        created_by: user,
        archived_at: Time.current
      )
    end
  end
end
