# frozen_string_literal: true

require "rails_helper"

RSpec.describe Tasks::SearchService do
  let(:team) { create(:team) }
  let(:project) { create(:project, team: team) }

  describe ".call" do
    def create_task_with(attributes = {})
      create(:task, { project: project }.merge(attributes))
    end

    def create_matching_task(membership)
      create_task_with(
        title: "資料作成",
        status: "in_progress",
        assignee_membership: membership,
        due_date: Date.new(2026, 12, 15),
        priority: "high"
      )
    end

    def combined_search_filters(membership)
      {
        keyword: "資料",
        status: "in_progress",
        assignee_id: membership.id,
        due_date_from: "2026-12-10",
        due_date_to: "2026-12-20",
        priority: "high"
      }
    end

    context "検索対象を取得する場合" do
      it "通常タスクとサブタスクを取得する" do
        task = create_task_with
        subtask = create_task_with(parent_task: task)

        result = described_class.call(team: team)

        expect(result).to contain_exactly(task, subtask)
      end

      it "別チームのタスクを除外する" do
        another_team = create(:team)
        another_project = create(:project, team: another_team)
        another_task = create(:task, project: another_project)

        result = described_class.call(team: team)

        expect(result).not_to include(another_task)
      end

      it "アーカイブ済みプロジェクトのタスクを除外する" do
        archived_project = create(
          :project,
          team: team,
          archived_at: Time.current
        )
        archived_task = create(:task, project: archived_project)

        result = described_class.call(team: team)

        expect(result).not_to include(archived_task)
      end

      it "ActiveRecordのRelationを返す" do
        create_task_with

        result = described_class.call(team: team)

        expect(result).to be_a(ActiveRecord::Relation)
      end
    end

    context "キーワードで検索する場合" do
      it "タイトルの部分一致で取得する" do
        matched_task = create_task_with(title: "資料作成タスク")
        create_task_with(title: "会議準備")

        result = described_class.call(
          team: team,
          filters: { keyword: "資料作成" }
        )

        expect(result).to contain_exactly(matched_task)
      end

      it "大文字小文字を区別せず取得する" do
        matched_task = create_task_with(title: "Rails Development")

        result = described_class.call(
          team: team,
          filters: { keyword: "rails" }
        )

        expect(result).to contain_exactly(matched_task)
      end

      it "空白のみの場合は絞り込まない" do
        first_task = create_task_with(title: "タスクA")
        second_task = create_task_with(title: "タスクB")

        result = described_class.call(
          team: team,
          filters: { keyword: "   " }
        )

        expect(result).to contain_exactly(first_task, second_task)
      end
    end

    context "ステータスで検索する場合" do
      it "指定したステータスのタスクを取得する" do
        matched_task = create_task_with(status: "in_progress")
        create_task_with(status: "not_started")

        result = described_class.call(
          team: team,
          filters: { status: "in_progress" }
        )

        expect(result).to contain_exactly(matched_task)
      end

      it "不正なステータスの場合は該当なしにする" do
        create_task_with

        result = described_class.call(
          team: team,
          filters: { status: "invalid" }
        )

        expect(result).to be_empty
      end
    end

    context "担当者で検索する場合" do
      it "指定した担当者のタスクを取得する" do
        membership = create(:team_membership, team: team)
        matched_task = create_task_with(
          assignee_membership: membership
        )
        create_task_with

        result = described_class.call(
          team: team,
          filters: { assignee_id: membership.id }
        )

        expect(result).to contain_exactly(matched_task)
      end

      it "未割当のタスクを取得する" do
        matched_task = create_task_with(assignee_membership: nil)
        membership = create(:team_membership, team: team)
        create_task_with(assignee_membership: membership)

        result = described_class.call(
          team: team,
          filters: { assignee_id: "unassigned" }
        )

        expect(result).to contain_exactly(matched_task)
      end

      it "不正な担当者IDの場合は該当なしにする" do
        create_task_with

        result = described_class.call(
          team: team,
          filters: { assignee_id: "invalid" }
        )

        expect(result).to be_empty
      end
    end

    context "期限で検索する場合" do
      it "指定した期間内のタスクを取得する" do
        from = Date.new(2026, 12, 10)
        to = Date.new(2026, 12, 20)

        first_task = create_task_with(due_date: from)
        middle_task = create_task_with(due_date: Date.new(2026, 12, 15))
        last_task = create_task_with(due_date: to)
        create_task_with(due_date: Date.new(2026, 12, 21))

        result = described_class.call(
          team: team,
          filters: {
            due_date_from: from.iso8601,
            due_date_to: to.iso8601
          }
        )

        expect(result).to contain_exactly(
          first_task,
          middle_task,
          last_task
        )
      end

      it "不正な日付の場合は例外を発生させる" do
        expect do
          described_class.call(
            team: team,
            filters: { due_date_from: "invalid" }
          )
        end.to raise_error(
          described_class::InvalidDateRange,
          "期限の日付が正しくありません。"
        )
      end

      it "開始日が終了日より後の場合は例外を発生させる" do
        expect do
          described_class.call(
            team: team,
            filters: {
              due_date_from: "2026-12-20",
              due_date_to: "2026-12-10"
            }
          )
        end.to raise_error(
          described_class::InvalidDateRange,
          "期限の開始日は終了日以前の日付を指定してください。"
        )
      end
    end

    context "優先度で検索する場合" do
      it "指定した優先度のタスクを取得する" do
        matched_task = create_task_with(priority: "high")
        create_task_with(priority: "medium")

        result = described_class.call(
          team: team,
          filters: { priority: "high" }
        )

        expect(result).to contain_exactly(matched_task)
      end

      it "不正な優先度の場合は該当なしにする" do
        create_task_with

        result = described_class.call(
          team: team,
          filters: { priority: "invalid" }
        )

        expect(result).to be_empty
      end
    end

    context "複数条件で検索する場合" do
      it "すべての条件に一致するタスクだけを取得する" do
        membership = create(:team_membership, team: team)
        matched_task = create_matching_task(membership)
        create_task_with(title: "資料作成")

        result = described_class.call(
          team: team,
          filters: combined_search_filters(membership)
        )

        expect(result).to contain_exactly(matched_task)
      end
    end
  end
end
