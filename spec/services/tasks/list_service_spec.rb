# frozen_string_literal: true

require "rails_helper"

RSpec.describe Tasks::ListService do
  let(:team) { create(:team) }
  let(:project) { create(:project, team: team) }

  describe ".call" do
    def create_task_with(attributes)
      create(:task, { project: project }.merge(attributes))
    end

    context "タスク一覧を取得する場合" do
      it "親タスクを手動順で取得する" do
        third_task = create_task_with(position: 2)
        first_task = create_task_with(position: 0)
        second_task = create_task_with(position: 1)

        result = described_class.call(project: project)

        expect(result).to eq([
                               first_task,
                               second_task,
                               third_task
                             ])
      end

      it "サブタスクを親タスクに紐づけて取得する" do
        parent_task = create_task_with(position: 0)
        subtask = create_task_with(parent_task: parent_task)

        result = described_class.call(project: project)

        expect(result.first.subtasks).to eq([subtask])
      end

      it "別の親タスクのサブタスクを混在させない" do
        first_parent = create_task_with(position: 0)
        second_parent = create_task_with(position: 1)

        first_subtask = create_task_with(parent_task: first_parent)
        second_subtask = create_task_with(parent_task: second_parent)

        result = described_class.call(project: project)

        expect(result.first.subtasks).to eq([first_subtask])
        expect(result.second.subtasks).to eq([second_subtask])
      end

      it "サブタスクがない親タスクも取得する" do
        parent_task = create_task_with(position: 0)

        result = described_class.call(project: project)

        expect(result).to eq([parent_task])
        expect(result.first.subtasks).to eq([])
      end

      it "サブタスクの関連付けをロード済みにする" do
        parent_task = create_task_with(position: 0)
        create_task_with(parent_task: parent_task)

        result = described_class.call(project: project)

        expect(result.first.association(:subtasks)).to be_loaded
      end
    end

    context "期限でソートする場合" do
      it "親タスクとサブタスクを期限の昇順で取得する" do
        late_parent = create_task_with(
          due_date: Date.new(2026, 12, 20),
          position: 0
        )
        early_parent = create_task_with(
          due_date: Date.new(2026, 12, 10),
          position: 1
        )

        late_subtask = create_task_with(
          parent_task: early_parent,
          due_date: Date.new(2026, 12, 25),
          position: 0
        )
        early_subtask = create_task_with(
          parent_task: early_parent,
          due_date: Date.new(2026, 12, 15),
          position: 1
        )

        result = described_class.call(
          project: project,
          sort_by: "due_date"
        )

        expect(result).to eq([early_parent, late_parent])
        expect(result.first.subtasks).to eq([
                                              early_subtask,
                                              late_subtask
                                            ])
      end

      it "期限なしのタスクを最後にする" do
        no_due_date = create_task_with(position: 0)
        due_date = create_task_with(
          due_date: Date.new(2026, 12, 20),
          position: 1
        )

        result = described_class.call(
          project: project,
          sort_by: "due_date"
        )

        expect(result).to eq([due_date, no_due_date])
      end
    end

    context "優先度でソートする場合" do
      it "親タスクとサブタスクを高・中・低の順で取得する" do
        low_parent = create_task_with(priority: "low", position: 0)
        high_parent = create_task_with(priority: "high", position: 1)

        low_subtask = create_task_with(
          parent_task: high_parent,
          priority: "low",
          position: 0
        )
        high_subtask = create_task_with(
          parent_task: high_parent,
          priority: "high",
          position: 1
        )

        result = described_class.call(
          project: project,
          sort_by: "priority"
        )

        expect(result).to eq([high_parent, low_parent])
        expect(result.first.subtasks).to eq([
                                               high_subtask,
                                               low_subtask
                                             ])
      end
    end

    context "ステータスでソートする場合" do
      it "親タスクとサブタスクを未着手・進行中・完了の順で取得する" do
        completed_parent = create_task_with(
          status: "completed",
          position: 0
        )
        not_started_parent = create_task_with(
          status: "not_started",
          position: 1
        )

        completed_subtask = create_task_with(
          parent_task: not_started_parent,
          status: "completed",
          position: 0
        )
        in_progress_subtask = create_task_with(
          parent_task: not_started_parent,
          status: "in_progress",
          position: 1
        )

        result = described_class.call(
          project: project,
          sort_by: "status"
        )

        expect(result).to eq([
                               not_started_parent,
                               completed_parent
                             ])
        expect(result.first.subtasks).to eq([
                                               in_progress_subtask,
                                               completed_subtask
                                             ])
      end
    end

    context "作成日でソートする場合" do
      it "親タスクとサブタスクを新しい順で取得する" do
        old_parent = create_task_with(
          created_at: Time.zone.parse("2026-11-01 10:00:00"),
          position: 0
        )
        new_parent = create_task_with(
          created_at: Time.zone.parse("2026-11-20 10:00:00"),
          position: 1
        )

        old_subtask = create_task_with(
          parent_task: new_parent,
          created_at: Time.zone.parse("2026-11-01 10:00:00"),
          position: 0
        )
        new_subtask = create_task_with(
          parent_task: new_parent,
          created_at: Time.zone.parse("2026-11-20 10:00:00"),
          position: 1
        )

        result = described_class.call(
          project: project,
          sort_by: "created_at"
        )

        expect(result).to eq([new_parent, old_parent])
        expect(result.first.subtasks).to eq([
                                               new_subtask,
                                               old_subtask
                                             ])
      end
    end

    context "不正なソート条件を指定した場合" do
      it "手動順にフォールバックする" do
        second_task = create_task_with(position: 1)
        first_task = create_task_with(position: 0)

        result = described_class.call(
          project: project,
          sort_by: "invalid"
        )

        expect(result).to eq([first_task, second_task])
      end
    end

    context "タスクが存在しない場合" do
      it "空の配列を返す" do
        result = described_class.call(project: project)

        expect(result).to eq([])
      end
    end
  end
end
