# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Task searches", type: :request do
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

  describe "GET /teams/:team_id/search" do
    context "Ownerの場合" do
      it "検索画面のリクエストを処理できる" do
        sign_in(owner)

        get team_search_path(team)

        expect(response).to have_http_status(:ok)
      end

      it "タスクの検索条件を指定してリクエストできる" do
        sign_in(owner)

        get team_search_path(team),
            params: {
              type: "tasks",
              keyword: "資料"
            }

        expect(response).to have_http_status(:ok)
      end

      it "不正な検索タイプを指定した場合は400を返す" do
        sign_in(owner)

        get team_search_path(team),
            params: {
              type: "invalid"
            }

        expect(response).to have_http_status(:bad_request)
      end
    end

    context "Guestの場合" do
      it "検索できる" do
        guest = create(:user, confirmed_at: Time.current)
        create(
          :team_membership,
          team: team,
          user: guest,
          role: "guest"
        )

        sign_in(guest)

        get team_search_path(team)

        expect(response).to have_http_status(:ok)
      end
    end

    context "チームに所属していない場合" do
      it "検索できず403を返す" do
        user = create(:user, confirmed_at: Time.current)

        sign_in(user)

        get team_search_path(team)

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        get team_search_path(team)

        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end
end
