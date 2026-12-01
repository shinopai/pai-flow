require "rails_helper"

RSpec.describe "Users::TaskDisplayPreferences", type: :request do
  let(:user) do
    create(
      :user,
      confirmed_at: Time.current,
      password: "password123",
      password_confirmation: "password123"
    )
  end

  describe "PATCH /users/task_display_preferences" do
    context "ログイン中の場合" do
      before do
        post user_session_path,
             params: {
               user: {
                 email: user.email,
                 password: "password123"
               }
             }

        expect(response).to redirect_to("/")
      end

      it "タスク表示形式を保存できること" do
        patch user_task_display_preferences_path,
              params: {
                task_display_preferences: {
                  last_selected_task_view: "kanban"
                }
              }

        expect(response).to have_http_status(:no_content)
        expect(user.reload.last_selected_task_view).to eq("kanban")
      end

      it "タスク一覧のソート条件を保存できること" do
        patch user_task_display_preferences_path,
              params: {
                task_display_preferences: {
                  last_selected_task_sort: "due_date"
                }
              }

        expect(response).to have_http_status(:no_content)
        expect(user.reload.last_selected_task_sort).to eq("due_date")
      end

      it "表示形式とソート条件を同時に保存できること" do
        patch user_task_display_preferences_path,
              params: {
                task_display_preferences: {
                  last_selected_task_view: "calendar",
                  last_selected_task_sort: "priority"
                }
              }

        expect(response).to have_http_status(:no_content)
        expect(user.reload.last_selected_task_view).to eq("calendar")
        expect(user.last_selected_task_sort).to eq("priority")
      end

      it "不正な表示形式の場合は保存できないこと" do
        patch user_task_display_preferences_path,
              params: {
                task_display_preferences: {
                  last_selected_task_view: "invalid"
                }
              }

        expect(response).to have_http_status(:unprocessable_content)
        expect(user.reload.last_selected_task_view).to eq("list")
      end

      it "不正なソート条件の場合は保存できないこと" do
        patch user_task_display_preferences_path,
              params: {
                task_display_preferences: {
                  last_selected_task_sort: "invalid"
                }
              }

        expect(response).to have_http_status(:unprocessable_content)
        expect(user.reload.last_selected_task_sort).to eq("manual")
      end
    end

    context "未ログインの場合" do
      it "ログイン画面へリダイレクトすること" do
        patch user_task_display_preferences_path,
              params: {
                task_display_preferences: {
                  last_selected_task_view: "kanban"
                }
              }

        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end
end
