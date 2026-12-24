# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Project deletion UI", type: :request do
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
  let!(:project) do
    create(
      :project,
      team: team,
      created_by: owner,
      assignee_membership: owner_membership,
      name: "削除確認テスト用プロジェクト"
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

  def deletion_form
  document = Nokogiri::HTML(response.body)
  button = document.at_css("button.project-detail__delete-button")
  button&.parent
end

  describe "GET /teams/:team_id/projects/:id" do
    context "Ownerの場合" do
      before do
        sign_in(owner)
      end

      it "未アーカイブのプロジェクトに削除ボタンを表示する" do
        get team_project_path(team, project)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("削除")
        expect(deletion_form).to be_present
      end

      it "アーカイブ済みのプロジェクトにも削除ボタンを表示する" do
        project.update!(archived_at: Time.current)

        get team_project_path(team, project)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("削除")
        expect(deletion_form).to be_present
      end
    end

    context "Memberの場合" do
      let(:member) { create(:user, confirmed_at: Time.current) }

      before do
        create(
          :team_membership,
          team: team,
          user: member,
          role: "member"
        )

        sign_in(member)
      end

      it "未アーカイブのプロジェクトに削除ボタンを表示する" do
        get team_project_path(team, project)

        expect(response).to have_http_status(:ok)
        expect(deletion_form).to be_present
      end

      it "アーカイブ済みのプロジェクトにも削除ボタンを表示する" do
        project.update!(archived_at: Time.current)

        get team_project_path(team, project)

        expect(response).to have_http_status(:ok)
        expect(deletion_form).to be_present
      end
    end

    context "Guestの場合" do
      let(:guest) { create(:user, confirmed_at: Time.current) }

      before do
        create(
          :team_membership,
          team: team,
          user: guest,
          role: "guest"
        )

        sign_in(guest)
      end

      it "削除ボタンを表示しない" do
        get team_project_path(team, project)

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("project-detail__delete-button")
      end
    end

    context "削除確認ダイアログ" do
      before do
        sign_in(owner)
      end

      it "対象名と取り消せないことを表示する" do
        get team_project_path(team, project)

        form = deletion_form

        expect(form).to be_present

        confirmation = form["data-turbo-confirm"]

        expect(confirmation).to include(project.name)
        expect(confirmation).to include("完全に削除")
        expect(confirmation).to include("この操作は取り消せません")
        expect(confirmation).to include("関連するタスク・サブタスク・コメント")
        expect(confirmation).to include("よろしいですか？")
      end
    end
  end
end