# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Searches", type: :request do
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

  def sign_in(user)
    post user_session_path,
         params: {
           user: {
             email: user.email,
             password: "password123"
           }
         }
  end

  def create_search_tasks(project:, count:, title:)
    count.times do |index|
      create(
        :task,
        project: project,
        created_by: owner,
        title: "#{title}#{index + 1}"
      )
    end
  end

  describe "GET /teams/:team_id/search" do
    context "Owner・Member・Guestの場合" do
      %w[owner member guest].each do |role|
        it "#{role}は検索結果画面を取得できる" do
          user = if role == "owner"
                   owner
                 else
                   member = create(:user, confirmed_at: Time.current)
                   create(
                     :team_membership,
                     team: team,
                     user: member,
                     role: role
                   )
                   member
                 end

          sign_in(user)

          get team_search_path(team)

          expect(response).to have_http_status(:ok)
        end
      end
    end

    context "プロジェクト検索の場合" do
      it "キーワードをProjects::ListServiceに渡す" do
        sign_in(owner)

        expect(Projects::ListService).to receive(:call).with(
          team: team,
          filters: { keyword: "資料" }
        ).and_call_original

        get team_search_path(team),
            params: {
              type: "projects",
              keyword: "資料"
            }

        expect(response).to have_http_status(:ok)
      end

      it "検索結果に該当プロジェクトを表示する" do
        project = create(
          :project,
          team: team,
          created_by: owner,
          name: "検索対象プロジェクト"
        )

        sign_in(owner)

        get team_search_path(team),
            params: {
              type: "projects",
              keyword: "検索対象"
            }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(project.name)
        expect(response.body).to include(
          team_project_path(team, project)
        )
      end
    end

    context "タスク・サブタスク検索の場合" do
      it "キーワードをTasks::SearchResultServiceに渡す" do
        sign_in(owner)

        expect(Tasks::SearchResultService).to receive(:call).with(
          team: team,
          filters: { keyword: "資料" },
          page: 1
        ).and_call_original

        get team_search_path(team),
            params: {
              type: "tasks",
              keyword: "資料"
            }

        expect(response).to have_http_status(:ok)
      end

      it "検索結果に該当タスクを表示する" do
        project = create(
          :project,
          team: team,
          created_by: owner
        )
        task = create(
          :task,
          project: project,
          created_by: owner,
          title: "検索対象タスク"
        )

        sign_in(owner)

        get team_search_path(team),
            params: {
              type: "tasks",
              keyword: "検索対象"
            }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(task.title)
        expect(response.body).to include(
          team_project_task_path(team, project, task)
        )
      end

      context "サブタスクの場合" do
        let!(:project) do
          create(
            :project,
            team: team,
            created_by: owner,
            name: "親プロジェクト"
          )
        end

        let!(:parent_task) do
          create(
            :task,
            project: project,
            created_by: owner,
            title: "親タスク"
          )
        end

        let!(:subtask) do
          create(
            :task,
            project: project,
            created_by: owner,
            parent_task: parent_task,
            title: "検索対象サブタスク"
          )
        end

        it "親タスク名とプロジェクト名を表示する" do
          sign_in(owner)

          get team_search_path(team),
              params: {
                type: "tasks",
                keyword: "検索対象"
              }

          expect(response).to have_http_status(:ok)
          expect(response.body).to include(subtask.title)
          expect(response.body).to include(parent_task.title)
          expect(response.body).to include(project.name)
          expect(response.body).to include("サブタスク")
        end
      end
    end

    context "検索対象の範囲" do
      it "アーカイブ済みプロジェクトを検索結果から除外する" do
        archived_project = create(
          :project,
          team: team,
          created_by: owner,
          name: "検索対象アーカイブプロジェクト",
          archived_at: Time.current
        )

        sign_in(owner)

        get team_search_path(team),
            params: {
              type: "projects",
              keyword: "検索対象アーカイブ"
            }

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include(archived_project.name)
      end

      it "アーカイブ済みプロジェクト配下のタスクを検索結果から除外する" do
        archived_project = create(
          :project,
          team: team,
          created_by: owner,
          name: "アーカイブプロジェクト",
          archived_at: Time.current
        )
        archived_task = create(
          :task,
          project: archived_project,
          created_by: owner,
          title: "検索対象アーカイブタスク"
        )

        sign_in(owner)

        get team_search_path(team),
            params: {
              type: "tasks",
              keyword: "検索対象アーカイブ"
            }

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include(archived_task.title)
      end

      it "他チームのプロジェクトを検索結果から除外する" do
        another_team = create(:team)
        another_project = create(
          :project,
          team: another_team,
          created_by: owner,
          name: "検索対象他チームプロジェクト"
        )

        sign_in(owner)

        get team_search_path(team),
            params: {
              type: "projects",
              keyword: "検索対象他チーム"
            }

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include(another_project.name)
      end

      it "他チームのプロジェクト配下のタスクを検索結果から除外する" do
        another_team = create(:team)
        another_project = create(
          :project,
          team: another_team,
          created_by: owner
        )
        another_task = create(
          :task,
          project: another_project,
          created_by: owner,
          title: "検索対象他チームタスク"
        )

        sign_in(owner)

        get team_search_path(team),
            params: {
              type: "tasks",
              keyword: "検索対象他チーム"
            }

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include(another_task.title)
      end
    end

    context "ページネーションの場合" do
      let!(:project) do
        create(
          :project,
          team: team,
          created_by: owner
        )
      end

      before do
        create_search_tasks(
          project: project,
          count: 21,
          title: "検索対象タスク"
        )
      end

      it "タスク検索結果を20件ずつ表示する" do
        sign_in(owner)

        get team_search_path(team),
            params: {
              type: "tasks",
              keyword: "検索対象"
            }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("全 21 件")
        expect(response.body).to include("1 / 2 ページ")
        expect(response.body).to include("次へ")
        expect(response.body.scan('class="search-results__item"').size).to eq(20)

        get team_search_path(team),
            params: {
              type: "tasks",
              keyword: "検索対象",
              page: 2
            }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("全 21 件")
        expect(response.body).to include("2 / 2 ページ")
        expect(response.body).to include("前へ")
        expect(response.body.scan('class="search-results__item"').size).to eq(1)
      end
    end

    context "キーワードが空の場合" do
      it "プロジェクト検索サービスを呼び出さない" do
        sign_in(owner)

        expect(Projects::ListService).not_to receive(:call)

        get team_search_path(team),
            params: {
              type: "projects",
              keyword: ""
            }

        expect(response).to have_http_status(:ok)
      end

      it "タスク検索サービスを呼び出さない" do
        sign_in(owner)

        expect(Tasks::SearchResultService).not_to receive(:call)

        get team_search_path(team),
            params: {
              type: "tasks",
              keyword: " "
            }

        expect(response).to have_http_status(:ok)
      end
    end

    context "検索対象が不正な場合" do
      it "400を返す" do
        sign_in(owner)

        get team_search_path(team),
            params: {
              type: "invalid",
              keyword: "資料"
            }

        expect(response).to have_http_status(:bad_request)
      end
    end

    context "チームに所属していない場合" do
      it "検索できず403を返す" do
        user = create(:user, confirmed_at: Time.current)

        sign_in(user)

        get team_search_path(team),
            params: {
              type: "projects",
              keyword: "資料"
            }

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        get team_search_path(team),
            params: {
              type: "projects",
              keyword: "資料"
            }

        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end
end
