# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Teams", type: :request do
  let(:user) do
    create(:user, confirmed_at: Time.current)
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

  describe "GET /teams" do
    context "ログインしている場合" do
      before do
        sign_in(user)
      end

      it "チーム一覧を表示できる" do
        create(:team_membership, user: user)

        get teams_path

        expect(response).to have_http_status(:ok)
      end

      it "初回アクセス時にチームを自動選択しない" do
        create(:team_membership, user: user)

        expect do
          get teams_path
        end.not_to(change { user.reload.last_selected_team_id })
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        get teams_path

        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "POST /teams/:id/select" do
    context "有効なチーム所属がある場合" do
      it "選択中のチームを別のチームに切り替えて保存し、チーム画面へリダイレクトする" do
        current_team = create(:team)
        new_team = create(:team)

        create(:team_membership, team: current_team, user: user)
        create(:team_membership, team: new_team, user: user)

        user.update!(last_selected_team: current_team)

        sign_in(user)

        expect do
          post select_team_path(new_team)
        end.to change { user.reload.last_selected_team_id }
          .from(current_team.id)
          .to(new_team.id)

        expect(response).to redirect_to(team_path(new_team))
      end
    end

    context "有効なチーム所属がない場合" do
      it "チームを選択できず403を返す" do
        team = create(:team)
        sign_in(user)

        expect do
          post select_team_path(team)
        end.not_to(change { user.reload.last_selected_team_id })

        expect(response).to have_http_status(:forbidden)
      end

      it "過去に所属していたチームを選択できない" do
        team = create(:team)
        create(
          :team_membership,
          team: team,
          user: user,
          status: "left",
          left_at: Time.current
        )

        sign_in(user)

        post select_team_path(team)

        expect(response).to have_http_status(:forbidden)
        expect(user.reload.last_selected_team_id).to be_nil
      end
    end
  end

  describe "GET /teams/:id" do
    context "有効なチーム所属がある場合" do
      it "ダッシュボード用データを取得してチーム画面を表示できる" do
        team = create(:team)
        create(:team_membership, team: team, user: user)

        sign_in(user)

        expect(Teams::DashboardDataService)
          .to receive(:call)
          .with(team: team, user: user)
          .and_return(tasks: [], projects: [])

        get team_path(team)

        expect(response).to have_http_status(:ok)
      end
    end

    context "ダッシュボードの表示内容" do
      it "自分に割り当てられた期限内のタスクとプロジェクトを表示する" do
        team = create(:team)
        membership = create(
          :team_membership,
          team: team,
          user: user
        )
        project = create(
          :project,
          team: team,
          created_by: user,
          name: "表示対象プロジェクト"
        )
        create(
          :task,
          project: project,
          created_by: user,
          assignee_membership: membership,
          title: "表示対象タスク",
          due_date: Date.current
        )

        sign_in(user)

        get team_path(team)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("表示対象タスク")
        expect(response.body).to include("表示対象プロジェクト")
      end

      it "自分のタスクと進行中プロジェクトがない場合は空表示を出す" do
        team = create(:team)
        create(:team_membership, team: team, user: user)

        sign_in(user)

        get team_path(team)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("期限が近いタスクはありません。")
        expect(response.body).to include("プロジェクトはまだありません。")
      end

      it "別チームのタスクとプロジェクトを表示しない" do
        team = create(:team)
        create(:team_membership, team: team, user: user)

        other_team = create(:team)
        other_membership = create(
          :team_membership,
          team: other_team,
          user: user
        )
        other_project = create(
          :project,
          team: other_team,
          created_by: user,
          name: "別チームのプロジェクト"
        )
        create(
          :task,
          project: other_project,
          created_by: user,
          assignee_membership: other_membership,
          title: "別チームのタスク",
          due_date: Date.current
        )

        sign_in(user)

        get team_path(team)

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("別チームのタスク")
        expect(response.body).not_to include("別チームのプロジェクト")
      end
    end

    context "有効なチーム所属がない場合" do
      it "チーム画面を表示できず403を返す" do
        team = create(:team)

        sign_in(user)

        expect(Teams::DashboardDataService).not_to receive(:call)

        get team_path(team)

        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe "PATCH /teams/:id" do
    context "Ownerの場合" do
      it "チーム名を変更してチーム画面へリダイレクトする" do
        team = create(:team)
        create(:team_membership, team: team, user: user, role: "owner")

        sign_in(user)

        expect do
          patch team_path(team), params: { team: { name: "新しいチーム名" } }
        end.to change { team.reload.name }.to("新しいチーム名")

        expect(response).to redirect_to(team_path(team))
      end

      it "空のチーム名では変更できず422を返す" do
        team = create(:team, name: "変更前のチーム名")
        create(:team_membership, team: team, user: user, role: "owner")

        sign_in(user)

        expect do
          patch team_path(team), params: { team: { name: "" } }
        end.not_to(change { team.reload.name })

        expect(response).to have_http_status(:unprocessable_content)
      end

      it "101文字のチーム名では変更できず422を返す" do
        team = create(:team, name: "変更前のチーム名")
        create(:team_membership, team: team, user: user, role: "owner")

        sign_in(user)

        expect do
          patch team_path(team), params: { team: { name: "あ" * 101 } }
        end.not_to(change { team.reload.name })

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context "Member・Guestの場合" do
      %w[member guest].each do |role|
        it "#{role}はチーム名を変更できず403を返す" do
          team = create(:team, name: "変更前のチーム名")
          create(:team_membership, team: team, user: user, role: role)

          sign_in(user)

          expect do
            patch team_path(team), params: { team: { name: "変更後のチーム名" } }
          end.not_to(change { team.reload.name })

          expect(response).to have_http_status(:forbidden)
        end
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        team = create(:team)

        patch team_path(team), params: { team: { name: "新しいチーム名" } }

        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end
end
