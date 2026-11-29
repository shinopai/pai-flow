# frozen_string_literal: true

require "rails_helper"

RSpec.describe Tasks::SearchResultService do
  let(:team) { create(:team) }
  let(:project) { create(:project, team: team) }

  describe ".call" do
    def create_task_with(attributes = {})
      create(:task, { project: project }.merge(attributes))
    end

    context "検索結果を取得する場合" do
      it "Kaminariのページネーションを適用する" do
        create_list(:task, 21, project: project)

        result = described_class.call(team: team)

        expect(result).to respond_to(:total_pages)
        expect(result).to respond_to(:total_count)
      end

      it "1ページあたり20件を取得する" do
        create_list(:task, 21, project: project)

        result = described_class.call(team: team, page: 1)

        expect(result.size).to eq(20)
        expect(result.total_count).to eq(21)
      end

      it "2ページ目の検索結果を取得する" do
        create_list(:task, 21, project: project)

        result = described_class.call(team: team, page: 2)

        expect(result.size).to eq(1)
        expect(result.total_count).to eq(21)
      end
    end

    context "サブタスクの表示用データを取得する場合" do
      it "親タスク名とプロジェクト名を取得できる" do
        parent_task = create_task_with(title: "親タスク")
        subtask = create_task_with(
          title: "サブタスク",
          parent_task: parent_task
        )

        result = described_class.call(team: team)
        searched_subtask = result.find(subtask.id)

        expect(searched_subtask.parent_task.title).to eq("親タスク")
        expect(searched_subtask.project.name).to eq(project.name)
      end
    end

    context "関連データを取得する場合" do
      it "プロジェクトと親タスクをEager Loadingする" do
        parent_task = create_task_with
        create_task_with(parent_task: parent_task)

        result = described_class.call(team: team)
        result.load

        expect(result.first.association(:project)).to be_loaded
        expect(result.last.association(:parent_task)).to be_loaded
      end

      it "担当者とユーザーをEager Loadingする" do
        membership = create(:team_membership, team: team)
        create_task_with(assignee_membership: membership)

        result = described_class.call(team: team)
        result.load

        task = result.first

        expect(task.association(:assignee_membership)).to be_loaded
        expect(
          task.assignee_membership.association(:user)
        ).to be_loaded
      end
    end
  end
end
