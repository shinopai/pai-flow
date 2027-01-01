require "rails_helper"

RSpec.describe Task, type: :model do
  describe "関連データの削除" do
    let!(:user) { create(:user) }
    let!(:team) { create(:team) }
    let!(:membership) { create(:team_membership, team:, user:) }

    let!(:project) do
      create(
        :project,
        team:,
        created_by: user,
        name: "テストプロジェクト",
        status: "順調"
      )
    end

    let!(:task) do
      create(
        :task,
        project:,
        created_by: user,
        title: "削除対象タスク",
        priority: "high",
        status: "not_started",
        position: 0
      )
    end

    let!(:subtask) do
      create(
        :task,
        project:,
        parent_task: task,
        created_by: user,
        title: "削除対象サブタスク",
        priority: "medium",
        status: "not_started",
        position: 0
      )
    end

    let!(:other_task) do
      create(
        :task,
        project:,
        created_by: user,
        title: "別のタスク",
        priority: "low",
        status: "not_started",
        position: 1
      )
    end

    let!(:comment) do
      create(:comment, task:, team_membership: membership, body: "タスクのコメント")
    end

    let!(:subtask_comment) do
      create(
        :comment,
        task: subtask,
        team_membership: membership,
        body: "サブタスクのコメント"
      )
    end

    it "Taskを削除するとSubtask・関連Commentが削除されること" do
      expect { task.destroy }
        .to change(Task, :count).by(-2)
        .and change(Comment, :count).by(-2)

      expect(Task.exists?(task.id)).to be false
      expect(Task.exists?(subtask.id)).to be false
      expect(Task.exists?(other_task.id)).to be true
      expect(Comment.exists?(comment.id)).to be false
      expect(Comment.exists?(subtask_comment.id)).to be false
      expect(Project.exists?(project.id)).to be true
    end
  end

  describe "validations" do
    it "FactoryBotで有効なTaskを生成できること" do
      task = build(:task)

      expect(task).to be_valid
    end

    it "projectが未設定の場合は無効であること" do
      task = build(:task, project: nil)

      expect(task).not_to be_valid
      expect(task.errors[:project]).to be_present
    end

    it "created_byが未設定の場合は無効であること" do
      task = build(:task, created_by: nil)

      expect(task).not_to be_valid
      expect(task.errors[:created_by]).to be_present
    end

    it "titleが空の場合は無効であること" do
      task = build(:task, title: nil)

      expect(task).not_to be_valid
      expect(task.errors[:title]).to be_present
    end

    it "titleが100文字の場合は有効であること" do
      task = build(:task, title: "あ" * 100)

      expect(task).to be_valid
    end

    it "titleが100文字を超える場合は無効であること" do
      task = build(:task, title: "あ" * 101)

      expect(task).not_to be_valid
      expect(task.errors[:title]).to be_present
    end

    it "descriptionが500文字の場合は有効であること" do
      task = build(:task, description: "あ" * 500)

      expect(task).to be_valid
    end

    it "descriptionが500文字を超える場合は無効であること" do
      task = build(:task, description: "あ" * 501)

      expect(task).not_to be_valid
      expect(task.errors[:description]).to be_present
    end

    it "descriptionが未設定でも有効であること" do
      task = build(:task, description: nil)

      expect(task).to be_valid
    end

    it "priorityにhighを指定した場合は有効であること" do
      task = build(:task, priority: "high")

      expect(task).to be_valid
    end

    it "priorityにmediumを指定した場合は有効であること" do
      task = build(:task, priority: "medium")

      expect(task).to be_valid
    end

    it "priorityにlowを指定した場合は有効であること" do
      task = build(:task, priority: "low")

      expect(task).to be_valid
    end

    it "priorityが未設定の場合は無効であること" do
      task = build(:task, priority: nil)

      expect(task).not_to be_valid
      expect(task.errors[:priority]).to be_present
    end

    it "priorityが許可されていない値の場合は無効であること" do
      task = build(:task, priority: "invalid")

      expect(task).not_to be_valid
      expect(task.errors[:priority]).to be_present
    end

    it "statusにnot_startedを指定した場合は有効であること" do
      task = build(:task, status: "not_started")

      expect(task).to be_valid
    end

    it "statusにin_progressを指定した場合は有効であること" do
      task = build(:task, status: "in_progress")

      expect(task).to be_valid
    end

    it "statusにcompletedを指定した場合は有効であること" do
      task = build(:task, status: "completed")

      expect(task).to be_valid
    end

    it "statusが未設定の場合は無効であること" do
      task = build(:task, status: nil)

      expect(task).not_to be_valid
      expect(task.errors[:status]).to be_present
    end

    it "statusが許可されていない値の場合は無効であること" do
      task = build(:task, status: "invalid")

      expect(task).not_to be_valid
      expect(task.errors[:status]).to be_present
    end

    it "positionに0を指定した場合は有効であること" do
      task = build(:task, position: 0)

      expect(task).to be_valid
    end

    it "positionに正の整数を指定した場合は有効であること" do
      task = build(:task, position: 10)

      expect(task).to be_valid
    end

    it "positionが負数の場合は無効であること" do
      task = build(:task, position: -1)

      expect(task).not_to be_valid
      expect(task.errors[:position]).to be_present
    end

    it "positionが整数以外の場合は無効であること" do
      task = build(:task, position: 1.5)

      expect(task).not_to be_valid
      expect(task.errors[:position]).to be_present
    end

    it "positionが未設定の場合は無効であること" do
      task = build(:task, position: nil)

      expect(task).not_to be_valid
      expect(task.errors[:position]).to be_present
    end

    it "due_dateに有効な日付を指定した場合は有効であること" do
      task = build(:task, due_date: Date.current)

      expect(task).to be_valid
    end

    it "due_dateが未設定でも有効であること" do
      task = build(:task, due_date: nil)

      expect(task).to be_valid
    end

    it "due_dateに不正な日付を指定した場合は無効であること" do
      task = build(:task, due_date: "invalid-date")

      expect(task).not_to be_valid
      expect(task.errors[:due_date]).to be_present
    end

    it "AssigneeとParent Taskが未設定でも有効であること" do
      task = build(:task, assignee_membership: nil, parent_task: nil)

      expect(task).to be_valid
    end

    it "同じProjectの通常TaskをParent Taskに指定した場合は有効であること" do
      parent_task = create(:task)
      task = build(
        :task,
        project: parent_task.project,
        parent_task:
      )

      expect(task).to be_valid
    end

    it "未保存のTaskをParent Taskに指定した場合は無効であること" do
      parent_task = build(:task)
      task = build(
        :task,
        project: parent_task.project,
        parent_task:
      )

      expect(task).not_to be_valid
      expect(task.errors[:parent_task]).to be_present
    end

    it "別のProjectに所属するTaskをParent Taskに指定した場合は無効であること" do
      parent_task = create(:task)
      other_project = create(:project)
      task = build(
        :task,
        project: other_project,
        parent_task:
      )

      expect(task).not_to be_valid
      expect(task.errors[:parent_task]).to be_present
    end

    it "SubtaskをParent Taskに指定した場合は無効であること" do
      parent_task = create(:task)
      subtask = create(
        :task,
        project: parent_task.project,
        parent_task:
      )
      task = build(
        :task,
        project: parent_task.project,
        parent_task: subtask
      )

      expect(task).not_to be_valid
      expect(task.errors[:parent_task]).to be_present
    end
  end

  describe "#overdue?" do
    it "期限が昨日で未着手の場合はtrueを返すこと" do
      task = build(:task, due_date: Date.current.yesterday, status: "not_started")

      expect(task.overdue?).to be true
    end

    it "期限が昨日で進行中の場合はtrueを返すこと" do
      task = build(:task, due_date: Date.current.yesterday, status: "in_progress")

      expect(task.overdue?).to be true
    end

    it "期限が昨日でも完了済みの場合はfalseを返すこと" do
      task = build(:task, due_date: Date.current.yesterday, status: "completed")

      expect(task.overdue?).to be false
    end

    it "期限が今日の場合はfalseを返すこと" do
      task = build(:task, due_date: Date.current)

      expect(task.overdue?).to be false
    end

    it "期限が明日の場合はfalseを返すこと" do
      task = build(:task, due_date: Date.current.tomorrow)

      expect(task.overdue?).to be false
    end

    it "期限が未設定の場合はfalseを返すこと" do
      task = build(:task, due_date: nil)

      expect(task.overdue?).to be false
    end
  end

  describe "associations" do
    it "Projectに所属すること" do
      project = create(:project)
      task = create(:task, project:)

      expect(task.project).to eq(project)
    end

    it "作成者のUserに所属すること" do
      user = create(:user)
      task = create(:task, created_by: user)

      expect(task.created_by).to eq(user)
    end

    it "担当者のTeamMembershipに所属すること" do
      membership = create(:team_membership)
      task = create(:task, assignee_membership: membership)

      expect(task.assignee_membership).to eq(membership)
    end

    it "Parent Taskに所属すること" do
      parent_task = create(:task)
      subtask = create(:task, project: parent_task.project, parent_task:)

      expect(subtask.parent_task).to eq(parent_task)
    end

    it "複数のSubtaskを持てること" do
      task = create(:task)
      subtasks = create_list(
        :task,
        2,
        project: task.project,
        parent_task: task
      )

      expect(task.subtasks).to match_array(subtasks)
    end

    it "複数のCommentを持てること" do
      task = create(:task)
      comments = create_list(:comment, 2, task:)

      expect(task.comments).to match_array(comments)
    end
  end
end
