require "rails_helper"

RSpec.describe "Users::Sessions", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  describe "POST /users/sign_in" do
    context "認証済みユーザーの場合" do
      let(:user) do
        create(
          :user,
          confirmed_at: Time.current,
          password: "password123",
          password_confirmation: "password123"
        )
      end

      it "最後に選択した有効なチームのダッシュボードへ遷移すること" do
        team = create(:team)
        create(:team_membership, team: team, user: user)
        user.update!(last_selected_team: team)

        post user_session_path,
             params: {
               user: {
                 email: user.email,
                 password: "password123"
               }
             }

        expect(response).to redirect_to(team_path(team))
        expect(user.reload.last_selected_team_id).to eq(team.id)
      end

      it "選択中のチームが無効な場合、別の有効なチームを選択して遷移すること" do
        invalid_team = create(:team)
        active_team = create(:team)

        create(
          :team_membership,
          team: invalid_team,
          user: user,
          status: "left",
          left_at: Time.current
        )

        create(
          :team_membership,
          team: active_team,
          user: user
        )

        user.update!(last_selected_team: invalid_team)

        post user_session_path,
             params: {
               user: {
                 email: user.email,
                 password: "password123"
               }
             }

        expect(response).to redirect_to(team_path(active_team))
        expect(user.reload.last_selected_team_id).to eq(active_team.id)
      end

      it "有効なチーム所属がない場合、招待一覧へ遷移すること" do
        post user_session_path,
             params: {
               user: {
                 email: user.email,
                 password: "password123"
               }
             }

        expect(response).to redirect_to(invitations_path)
        expect(user.reload.last_selected_team_id).to be_nil
      end

      it "選択中のチームが無効で他に有効なチームがない場合、選択を解除して招待一覧へ遷移すること" do
        invalid_team = create(:team)

        create(
          :team_membership,
          team: invalid_team,
          user: user,
          status: "left",
          left_at: Time.current
        )

        user.update!(last_selected_team: invalid_team)

        post user_session_path,
             params: {
               user: {
                 email: user.email,
                 password: "password123"
               }
             }

        expect(response).to redirect_to(invitations_path)
        expect(user.reload.last_selected_team_id).to be_nil
      end

      it "ログイン後に認証が必要なページへアクセスできること" do
        post user_session_path,
             params: {
               user: {
                 email: user.email,
                 password: "password123"
               }
             }

        get edit_user_registration_path

        expect(response).to have_http_status(:ok)
      end

      it "パスワードが間違っている場合、ログインできないこと" do
        post user_session_path,
             params: {
               user: {
                 email: user.email,
                 password: "wrong_password"
               }
             }

        expect(response).to have_http_status(422)
        expect(flash[:alert]).to be_present
      end

      it "ログイン失敗が4回の場合、アカウントがロックされないこと" do
        4.times do
          post user_session_path,
               params: {
                 user: {
                   email: user.email,
                   password: "wrong_password"
                 }
               }
        end

        expect(user.reload.failed_attempts).to eq(4)
        expect(user.access_locked?).to be(false)
      end

      it "ログイン失敗が5回目に達すると、アカウントがロックされること" do
        5.times do
          post user_session_path,
               params: {
                 user: {
                   email: user.email,
                   password: "wrong_password"
                 }
               }
        end

        user.reload

        expect(user.failed_attempts).to eq(5)
        expect(user.access_locked?).to be(true)
        expect(user.locked_at).to be_present
      end

      it "アカウントロック中は正しいパスワードでもログインできないこと" do
        5.times do
          post user_session_path,
               params: {
                 user: {
                   email: user.email,
                   password: "wrong_password"
                 }
               }
        end

        post user_session_path,
             params: {
               user: {
                 email: user.email,
                 password: "password123"
               }
             }

        expect(response).to have_http_status(422)
        expect(flash[:alert]).to be_present
        expect(user.reload.access_locked?).to be(true)
      end

      it "ロックから30分経過すると自動解除され、ログインできること" do
        5.times do
          post user_session_path,
               params: {
                 user: {
                   email: user.email,
                   password: "wrong_password"
                 }
               }
        end

        travel_to(30.minutes.from_now + 1.second) do
          post user_session_path,
               params: {
                 user: {
                   email: user.email,
                   password: "password123"
                 }
               }

          expect(response).to redirect_to(invitations_path)
          expect(user.reload.access_locked?).to be(false)
          expect(user.failed_attempts).to eq(0)
        end
      end
    end

    context "未認証ユーザーの場合" do
      it "ログインできずログイン画面に戻されること" do
        user = create(
          :user,
          confirmed_at: nil,
          password: "password123",
          password_confirmation: "password123"
        )

        post user_session_path,
             params: {
               user: {
                 email: user.email,
                 password: "password123"
               }
             }

        expect(response).to redirect_to(new_user_session_path)
        expect(flash[:alert]).to be_present
      end
    end
  end

  describe "DELETE /users/sign_out" do
    let(:user) do
      create(
        :user,
        confirmed_at: Time.current,
        password: "password123",
        password_confirmation: "password123"
      )
    end

    before do
      post user_session_path,
           params: {
             user: {
               email: user.email,
               password: "password123"
             }
           }

      expect(response).to redirect_to(invitations_path)
    end

    it "ログアウトに成功し、ログイン画面へ遷移すること" do
      delete destroy_user_session_path

      expect(response).to redirect_to(new_user_session_path)
    end

    it "ログアウト後は認証が必要なページにアクセスできないこと" do
      delete destroy_user_session_path

      get edit_user_registration_path

      expect(response).to redirect_to(new_user_session_path)
    end
  end
end
