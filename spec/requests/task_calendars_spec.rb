# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Task Calendars", type: :request do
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

  let(:calendar_path) do
    team_project_calendar_path(
      team,
      project,
      month: "2026-12"
    )
  end

  def sign_in(user)
    user.update!(last_selected_task_view: "calendar")

    post user_session_path,
         params: {
           user: {
             email: user.email,
             password: "password123"
           }
         }
  end

  def visit_calendar(user)
    sign_in(user)
    get calendar_path
  end

  def update_task_due_date(user, task, due_date)
    sign_in(user)

    patch team_project_update_task_due_date_path(
      team,
      project,
      task
    ), params: {
      due_date: due_date
    }
  end

  describe "GET /teams/:team_id/projects/:project_id/calendar" do
    context "Ownerの場合" do
      it "カレンダー画面を表示できる" do
        sign_in(owner)

        get calendar_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("カレンダー")
        expect(response.body).to include(project.name)
        expect(response.body).to include("2026年12月")
        expect(response.body).to include("前月")
        expect(response.body).to include("翌月")
      end

      it "選択月に期限のあるタスクがない場合は空表示を行う" do
        sign_in(owner)

        get calendar_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(
          "この月に期限が設定されたタスクはありません。"
        )
      end

      it "選択月に期限のあるタスクがある場合は該当日に表示する" do
        task = create(
          :task,
          project: project,
          created_by: owner,
          title: "期限ありタスク",
          due_date: Date.new(2026, 12, 15)
        )

        sign_in(owner)

        get calendar_path

        expect(response).to have_http_status(:ok)

        calendar_day = Nokogiri::HTML(response.body).at_css(
          '.task-calendar__day[data-date="2026-12-15"]'
        )

        expect(calendar_day).not_to be_nil

        task_titles = calendar_day.css(".task-calendar__task-title").map do |element|
          element.text.strip
        end

        expect(task_titles).to include(task.title)
      end

      it "隣接月だけに期限のあるタスクがある場合は空表示を行う" do
        task = create(
          :task,
          project: project,
          created_by: owner,
          title: "翌月のタスク",
          due_date: Date.new(2027, 1, 1)
        )

        sign_in(owner)

        get calendar_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(task.title)
        expect(response.body).to include(
          "この月に期限が設定されたタスクはありません。"
        )
      end

      it "期限のあるタスクを該当日に表示する" do
        task = create(
          :task,
          project: project,
          created_by: owner,
          title: "期限ありタスク",
          due_date: Date.new(2026, 12, 15)
        )

        sign_in(owner)

        get calendar_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(task.title)
        expect(response.body).to include(
          team_project_task_path(team, project, task)
        )
      end

      it "期限のないタスクを表示しない" do
        task = create(
          :task,
          project: project,
          created_by: owner,
          title: "期限なしタスク",
          due_date: nil
        )

        sign_in(owner)

        get calendar_path

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include(task.title)
      end

      it "サブタスクを該当日に表示する" do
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
          title: "期限ありサブタスク",
          due_date: Date.new(2026, 12, 20)
        )

        sign_in(owner)

        get calendar_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(subtask.title)
        expect(response.body).to include("サブタスク")
        expect(response.body).to include(
          team_project_task_path(team, project, subtask)
        )
      end

      it "前月と翌月のリンクに正しい年月を指定する" do
        sign_in(owner)

        get calendar_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(
          team_project_calendar_path(
            team,
            project,
            month: "2026-11"
          )
        )
        expect(response.body).to include(
          team_project_calendar_path(
            team,
            project,
            month: "2027-01"
          )
        )
      end

      it "指定した年月のカレンダーを表示する" do
        sign_in(owner)

        get team_project_calendar_path(
          team,
          project,
          month: "2027-01"
        )

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("2027年01月")
      end
    end

    context "Guestの場合" do
      it "カレンダー画面を閲覧できる" do
        guest = create(:user, confirmed_at: Time.current)
        create(
          :team_membership,
          team: team,
          user: guest,
          role: "guest"
        )

        visit_calendar(guest)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("カレンダー")
      end
    end

    context "チームに所属していない場合" do
      it "カレンダー画面を閲覧できず403を返す" do
        user = create(:user, confirmed_at: Time.current)

        visit_calendar(user)

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "別チームのプロジェクトを指定した場合" do
      it "カレンダー画面を表示できず404を返す" do
        another_team = create(:team)
        another_project = create(
          :project,
          team: another_team,
          created_by: owner
        )

        sign_in(owner)

        get team_project_calendar_path(team, another_project)

        expect(response).to have_http_status(:not_found)
      end
    end

    context "アーカイブ済みプロジェクトの場合" do
      it "カレンダー画面を閲覧できる" do
        project.update!(archived_at: Time.current)

        sign_in(owner)

        get calendar_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("カレンダー")
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        get calendar_path

        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "PATCH /teams/:team_id/projects/:project_id/tasks/:id/due_date" do
    let!(:task) do
      create(
        :task,
        project: project,
        created_by: owner,
        title: "期限変更対象タスク",
        due_date: Date.new(2026, 12, 15)
      )
    end

    context "Ownerの場合" do
      it "タスクの期限を変更できる" do
        new_due_date = Date.new(2027, 1, 31)

        update_task_due_date(
          owner,
          task,
          new_due_date.to_s
        )

        expect(response).to have_http_status(:ok)
        expect(task.reload.due_date).to eq(new_due_date)
        expect(JSON.parse(response.body)).to eq(
          "task_id" => task.id,
          "due_date" => new_due_date.iso8601
        )
      end

      it "タスクの期限を解除できる" do
        update_task_due_date(owner, task, "")

        expect(response).to have_http_status(:ok)
        expect(task.reload.due_date).to be_nil
      end
    end

    context "Memberの場合" do
      it "タスクの期限を変更できる" do
        member = create(:user, confirmed_at: Time.current)
        create(
          :team_membership,
          team: team,
          user: member,
          role: "member"
        )
        new_due_date = Date.new(2027, 2, 28)

        update_task_due_date(
          member,
          task,
          new_due_date.to_s
        )

        expect(response).to have_http_status(:ok)
        expect(task.reload.due_date).to eq(new_due_date)
      end
    end

    context "Guestの場合" do
      it "期限を変更できず403を返す" do
        guest = create(:user, confirmed_at: Time.current)
        create(
          :team_membership,
          team: team,
          user: guest,
          role: "guest"
        )
        original_due_date = task.due_date

        update_task_due_date(
          guest,
          task,
          "2027-01-31"
        )

        expect(response).to have_http_status(:forbidden)
        expect(task.reload.due_date).to eq(original_due_date)
      end
    end

    context "チームに所属していない場合" do
      it "期限を変更できず403を返す" do
        user = create(:user, confirmed_at: Time.current)
        original_due_date = task.due_date

        update_task_due_date(
          user,
          task,
          "2027-01-31"
        )

        expect(response).to have_http_status(:forbidden)
        expect(task.reload.due_date).to eq(original_due_date)
      end
    end

    context "サブタスクの場合" do
      it "サブタスクの期限を変更できる" do
        parent_task = create(
          :task,
          project: project,
          created_by: owner
        )
        subtask = create(
          :task,
          project: project,
          created_by: owner,
          parent_task: parent_task,
          due_date: Date.new(2026, 12, 20)
        )
        new_due_date = Date.new(2027, 3, 15)

        update_task_due_date(
          owner,
          subtask,
          new_due_date.to_s
        )

        expect(response).to have_http_status(:ok)
        expect(subtask.reload.due_date).to eq(new_due_date)
      end
    end

    context "アーカイブ済みプロジェクトの場合" do
      it "期限を変更できず403を返す" do
        project.update!(archived_at: Time.current)
        original_due_date = task.due_date

        update_task_due_date(
          owner,
          task,
          "2027-01-31"
        )

        expect(response).to have_http_status(:forbidden)
        expect(task.reload.due_date).to eq(original_due_date)
      end
    end

    context "別プロジェクトのタスクを指定した場合" do
      it "期限を変更できず404を返す" do
        another_project = create(
          :project,
          team: team,
          created_by: owner,
          assignee_membership: owner_membership
        )
        another_task = create(
          :task,
          project: another_project,
          created_by: owner,
          due_date: Date.new(2026, 12, 20)
        )
        original_due_date = another_task.due_date

        sign_in(owner)

        patch team_project_update_task_due_date_path(
          team,
          project,
          another_task
        ), params: {
          due_date: "2027-01-31"
        }

        expect(response).to have_http_status(:not_found)
        expect(another_task.reload.due_date).to eq(original_due_date)
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        patch team_project_update_task_due_date_path(
          team,
          project,
          task
        ), params: {
          due_date: "2027-01-31"
        }

        expect(response).to redirect_to(new_user_session_path)
        expect(task.reload.due_date).to eq(Date.new(2026, 12, 15))
      end
    end
  end
end
