# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Task Kanban", type: :request do
  let!(:team) { create(:team) }
  let!(:owner) { create(:user, confirmed_at: Time.current) }
  let!(:owner_membership) do
    create(
      :team_membership,
      team: team,
      user: owner,
      role: "owner"
    )
  end

  let(:project) do
    create(
      :project,
      team: team,
      created_by: owner,
      assignee_membership: owner_membership
    )
  end

  def sign_in(user)
    user.update!(last_selected_task_view: "kanban")

    post user_session_path,
         params: {
           user: {
             email: user.email,
             password: "password123"
           }
         }
  end

  def visit_kanban(user)
    sign_in(user)
    get team_project_kanban_path(team, project)
  end

  describe "GET /teams/:team_id/projects/:project_id/kanban" do
    context "Ownerの場合" do
      it "カンバン画面を表示できる" do
        sign_in(owner)

        get team_project_kanban_path(team, project)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("カンバン")
        expect(response.body).to include(project.name)
        expect(response.body).to include("未着手")
        expect(response.body).to include("進行中")
        expect(response.body).to include("完了")
      end

      it "ステータスごとにタスクを表示する" do
        not_started_task = create(
          :task,
          project: project,
          created_by: owner,
          title: "未着手タスク",
          status: "not_started"
        )
        in_progress_task = create(
          :task,
          project: project,
          created_by: owner,
          title: "進行中タスク",
          status: "in_progress"
        )
        completed_task = create(
          :task,
          project: project,
          created_by: owner,
          title: "完了タスク",
          status: "completed"
        )

        sign_in(owner)

        get team_project_kanban_path(team, project)

        expect(response).to have_http_status(:ok)

        expect(response.body).to include(not_started_task.title)
        expect(response.body).to include(in_progress_task.title)
        expect(response.body).to include(completed_task.title)
      end

      it "サブタスクを独立したカードとして表示する" do
        parent_task = create(
          :task,
          project: project,
          created_by: owner,
          title: "親タスク"
        )
        subtask = create(
          :task,
          project: project,
          created_by: owner,
          parent_task: parent_task,
          title: "サブタスク",
          status: "in_progress"
        )

        sign_in(owner)

        get team_project_kanban_path(team, project)

        expect(response).to have_http_status(:ok)

        expect(response.body).to include(subtask.title)
        expect(response.body).to include("親タスク：#{parent_task.title}")
      end

      it "担当者・期限・優先度を表示する" do
        assignee = create(:user, confirmed_at: Time.current)
        membership = create(
          :team_membership,
          team: team,
          user: assignee,
          role: "member"
        )
        task = create(
          :task,
          project: project,
          created_by: owner,
          title: "表示確認タスク",
          assignee_membership: membership,
          due_date: Date.new(2026, 12, 31),
          priority: "high"
        )

        sign_in(owner)

        get team_project_kanban_path(team, project)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(task.title)
        expect(response.body).to include(assignee.name)
        expect(response.body).to include(
          I18n.l(task.due_date, format: :default)
        )
        expect(response.body).to include("高")
      end

      it "期限超過の未完了タスクに期限超過を表示する" do
        task = create(
          :task,
          project: project,
          created_by: owner,
          title: "期限超過タスク",
          due_date: Date.yesterday,
          status: "in_progress"
        )

        sign_in(owner)

        get team_project_kanban_path(team, project)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(task.title)
        expect(response.body).to include("期限超過")
      end

      it "タスクがない場合はボード全体の空表示を行う" do
        sign_in(owner)

        get team_project_kanban_path(team, project)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(
          "タスクはまだ登録されていません。"
        )
        expect(response.body).not_to include(
          "このステータスのタスクはありません。"
        )
      end

      it "一部のステータスにタスクがない場合は列単位の空表示を行う" do
        create(
          :task,
          project: project,
          created_by: owner,
          title: "未着手タスク",
          status: "not_started"
        )

        sign_in(owner)

        get team_project_kanban_path(team, project)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("未着手タスク")
        expect(response.body).to include(
          "このステータスのタスクはありません。"
        )
        expect(response.body).not_to include(
          "タスクはまだ登録されていません。"
        )
      end
    end

    context "Guestの場合" do
      it "カンバン画面を閲覧できる" do
        guest = create(:user, confirmed_at: Time.current)
        create(
          :team_membership,
          team: team,
          user: guest,
          role: "guest"
        )

        visit_kanban(guest)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("カンバン")
      end
    end

    context "チームに所属していない場合" do
      it "カンバン画面を閲覧できず403を返す" do
        user = create(:user, confirmed_at: Time.current)

        visit_kanban(user)

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "別チームのプロジェクトを指定した場合" do
      it "カンバン画面を表示できず404を返す" do
        another_team = create(:team)
        another_project = create(
          :project,
          team: another_team,
          created_by: owner
        )

        sign_in(owner)

        get team_project_kanban_path(team, another_project)

        expect(response).to have_http_status(:not_found)
      end
    end

    context "アーカイブ済みプロジェクトの場合" do
      it "カンバン画面を閲覧できる" do
        project.update!(archived_at: Time.current)

        sign_in(owner)

        get team_project_kanban_path(team, project)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("カンバン")
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        get team_project_kanban_path(team, project)

        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end
end
