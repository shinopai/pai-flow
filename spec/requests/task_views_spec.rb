# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Task views", type: :request do
  let!(:team) { create(:team) }
  let!(:owner) { create(:user, confirmed_at: Time.current) }
  let!(:membership) do
    create(
      :team_membership,
      team: team,
      user: owner,
      role: "owner"
    )
  end
  let!(:project) do
    create(
      :project,
      team: team,
      created_by: owner,
      assignee_membership: membership
    )
  end

  def sign_in(user)
    post user_session_path,
         params: {
           user: {
             email: user.email,
             password: "password123"
           }
         }
  end

  describe "GET /teams/:team_id/projects/:project_id/tasks" do
    before do
      sign_in(owner)
    end

    context "保存済みの表示形式がlistの場合" do
      it "タスク一覧を表示する" do
        get team_project_tasks_path(team, project)

        expect(response).to have_http_status(:ok)
      end
    end

    context "保存済みの表示形式がkanbanの場合" do
      it "カンバン画面へリダイレクトする" do
        owner.update!(last_selected_task_view: "kanban")

        get team_project_tasks_path(team, project)

        expect(response).to redirect_to(
          team_project_kanban_path(team, project)
        )
      end
    end

    context "保存済みの表示形式がcalendarの場合" do
      it "カレンダー画面へリダイレクトする" do
        owner.update!(last_selected_task_view: "calendar")

        get team_project_tasks_path(team, project)

        expect(response).to redirect_to(
          team_project_calendar_path(team, project)
        )
      end
    end
  end
end
