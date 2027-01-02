# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Projects", type: :request do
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
      assignee_membership: owner_membership,
      name: "変更前のプロジェクト",
      description: "変更前の説明",
      due_date: Date.new(2026, 12, 31),
      status: "順調"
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

  def create_project(
    name:,
    status: "順調",
    due_date: nil,
    assignee_membership: owner_membership,
    archived_at: nil
  )
    create(
      :project,
      team: team,
      created_by: owner,
      assignee_membership: assignee_membership,
      name: name,
      status: status,
      due_date: due_date,
      archived_at: archived_at
    )
  end

  def displayed_project_names
    Nokogiri::HTML(response.body)
            .css(".project-list__name-link")
            .map { |element| element.text.strip }
  end

  describe "GET /teams/:team_id/projects" do
    context "Owner・Member・Guestの場合" do
      %w[owner member guest].each do |role|
        it "#{role}はプロジェクト一覧を取得できる" do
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

          get team_projects_path(team)

          expect(response).to have_http_status(:ok)
        end
      end
    end

    context "プロジェクトが存在しない場合" do
      it "プロジェクトがまだないことを表示する" do
        sign_in(owner)

        get team_projects_path(team)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(
          "プロジェクトはまだありません。"
        )
        expect(response.body).to include(
          "プロジェクトを作成すると、ここに一覧が表示されます。"
        )
      end
    end

    context "検索結果が0件の場合" do
      it "検索条件に一致するプロジェクトがないことを表示する" do
        sign_in(owner)

        get team_projects_path(team),
            params: {
              keyword: "該当しないプロジェクト"
            }

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(
          "条件に一致するプロジェクトはありません。"
        )
        expect(response.body).not_to include(
          "プロジェクトはまだありません。"
        )
      end
    end

    context "検索条件にエラーがある場合" do
      it "空状態を表示せず検索エラーを表示する" do
        sign_in(owner)

        get team_projects_path(team),
            params: {
              due_date_from: "2027-01-01",
              due_date_to: "2026-12-31"
            }

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).not_to include(
          "プロジェクトはまだありません。"
        )
        expect(response.body).not_to include(
          "条件に一致するプロジェクトはありません。"
        )
      end
    end

    context "チームに所属していない場合" do
      it "プロジェクト一覧を取得できず403を返す" do
        user = create(:user, confirmed_at: Time.current)

        sign_in(user)

        get team_projects_path(team)

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        get team_projects_path(team)

        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context "検索条件を指定した場合" do
      it "検索条件をListServiceに渡す" do
        sign_in(owner)

        filters = {
          keyword: "プロジェクト",
          status: "順調",
          assignee_id: "unassigned",
          due_date_from: "2026-12-01",
          due_date_to: "2026-12-31",
          sort: "due_date"
        }

        expect(Projects::ListService).to receive(:call).with(
          team: team,
          filters: filters
        ).and_call_original

        get team_projects_path(team), params: filters

        expect(response).to have_http_status(:ok)
      end
    end

    context "期限の指定が不正な場合" do
      it "開始日が終了日より後なら422を返す" do
        sign_in(owner)

        get team_projects_path(team),
            params: {
              due_date_from: "2027-01-01",
              due_date_to: "2026-12-31"
            }

        expect(response).to have_http_status(:unprocessable_content)
      end

      it "不正な日付なら422を返す" do
        sign_in(owner)

        get team_projects_path(team),
            params: {
              due_date_from: "invalid-date"
            }

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context "キーワードで検索した場合" do
      it "プロジェクト名の部分一致で絞り込む" do
        matching_project = create_project(name: "営業管理プロジェクト")
        create_project(name: "開発管理プロジェクト")

        sign_in(owner)

        get team_projects_path(team),
            params: {
              keyword: "営業管理"
            }

        expect(response).to have_http_status(:ok)
        expect(displayed_project_names).to include(matching_project.name)
        expect(displayed_project_names).not_to include(
          "開発管理プロジェクト"
        )
      end
    end

    context "ステータスで絞り込んだ場合" do
      it "指定したステータスのプロジェクトだけを表示する" do
        matching_project = create_project(
          name: "リスクありプロジェクト",
          status: "リスクあり"
        )
        create_project(
          name: "順調プロジェクト",
          status: "順調"
        )

        sign_in(owner)

        get team_projects_path(team),
            params: {
              status: "リスクあり"
            }

        expect(response).to have_http_status(:ok)
        expect(displayed_project_names).to include(matching_project.name)
        expect(displayed_project_names).not_to include("順調プロジェクト")
      end
    end

    context "担当者で絞り込んだ場合" do
      it "指定した担当者のプロジェクトだけを表示する" do
        member = create(:user, confirmed_at: Time.current)
        membership = create(
          :team_membership,
          team: team,
          user: member,
          role: "member"
        )

        matching_project = create_project(
          name: "Member担当プロジェクト",
          assignee_membership: membership
        )
        create_project(name: "Owner担当プロジェクト")

        sign_in(owner)

        get team_projects_path(team),
            params: {
              assignee_id: membership.id
            }

        expect(response).to have_http_status(:ok)
        expect(displayed_project_names).to include(matching_project.name)
        expect(displayed_project_names).not_to include(
          "Owner担当プロジェクト"
        )
      end

      it "担当者未設定のプロジェクトだけを表示する" do
        matching_project = create_project(
          name: "担当者未設定プロジェクト",
          assignee_membership: nil
        )
        create_project(name: "担当者設定済みプロジェクト")

        sign_in(owner)

        get team_projects_path(team),
            params: {
              assignee_id: "unassigned"
            }

        expect(response).to have_http_status(:ok)
        expect(displayed_project_names).to include(matching_project.name)
        expect(displayed_project_names).not_to include(
          "担当者設定済みプロジェクト"
        )
      end
    end

    context "期限で絞り込んだ場合" do
      it "指定した期限の範囲内のプロジェクトだけを表示する" do
        matching_project = create_project(
          name: "期限内プロジェクト",
          due_date: Date.new(2026, 12, 15)
        )
        create_project(
          name: "期限範囲外プロジェクト",
          due_date: Date.new(2027, 1, 15)
        )

        sign_in(owner)

        get team_projects_path(team),
            params: {
              due_date_from: "2026-12-01",
              due_date_to: "2026-12-31"
            }

        expect(response).to have_http_status(:ok)
        expect(displayed_project_names).to include(matching_project.name)
        expect(displayed_project_names).not_to include(
          "期限範囲外プロジェクト"
        )
      end
    end

    context "並び替えを指定した場合" do
      it "期限の昇順で表示する" do
        later_project = create_project(
          name: "後日期限プロジェクト",
          due_date: Date.new(2027, 1, 31)
        )
        earlier_project = create_project(
          name: "早日期限プロジェクト",
          due_date: Date.new(2026, 12, 15)
        )

        sign_in(owner)

        get team_projects_path(team),
            params: {
              sort: "due_date"
            }

        expect(response).to have_http_status(:ok)

        displayed_names = displayed_project_names

        expect(displayed_names.index(earlier_project.name))
          .to be < displayed_names.index(later_project.name)
      end

      it "名前の昇順で表示する" do
        z_project = create_project(name: "Zプロジェクト")
        a_project = create_project(name: "Aプロジェクト")

        sign_in(owner)

        get team_projects_path(team),
            params: {
              sort: "name"
            }

        expect(response).to have_http_status(:ok)

        displayed_names = displayed_project_names

        expect(displayed_names.index(a_project.name))
          .to be < displayed_names.index(z_project.name)
      end
    end

    context "アーカイブ済みプロジェクトが存在する場合" do
      it "通常の一覧にはアーカイブ済みプロジェクトを表示しない" do
        create_project(
          name: "アーカイブ済みプロジェクト",
          archived_at: Time.current
        )
        active_project = create_project(name: "通常プロジェクト")

        sign_in(owner)

        get team_projects_path(team)

        expect(response).to have_http_status(:ok)
        expect(displayed_project_names).to include(active_project.name)
        expect(displayed_project_names).not_to include(
          "アーカイブ済みプロジェクト"
        )
      end
    end

    context "ページネーション" do
      it "1ページあたり20件まで表示する" do
        21.times do |index|
          create_project(name: "ページネーション用プロジェクト#{index}")
        end

        sign_in(owner)

        get team_projects_path(team)

        expect(response).to have_http_status(:ok)
        expect(displayed_project_names.size).to eq(20)
      end
    end
  end

  describe "GET /teams/:team_id/projects/new" do
    context "Owner・Memberの場合" do
      %w[owner member].each do |role|
        it "#{role}はプロジェクト作成画面を取得できる" do
          user = if role == "owner"
                   owner
                 else
                   member = create(:user, confirmed_at: Time.current)
                   create(
                     :team_membership,
                     team: team,
                     user: member,
                     role: "member"
                   )
                   member
                 end

          sign_in(user)

          get new_team_project_path(team)

          expect(response).to have_http_status(:ok)
        end
      end
    end

    context "Guestの場合" do
      it "プロジェクト作成画面を取得できず403を返す" do
        guest = create(:user, confirmed_at: Time.current)
        create(:team_membership, team: team, user: guest, role: "guest")

        sign_in(guest)

        get new_team_project_path(team)

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        get new_team_project_path(team)

        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "POST /teams/:team_id/projects" do
    context "Owner・Memberの場合" do
      %w[owner member].each do |role|
        it "#{role}はプロジェクトを作成でき、作成者が初期担当者になる" do
          user = if role == "owner"
                   owner
                 else
                   member = create(:user, confirmed_at: Time.current)
                   create(
                     :team_membership,
                     team: team,
                     user: member,
                     role: "member"
                   )
                   member
                 end

          sign_in(user)

          expect do
            post team_projects_path(team),
                 params: {
                   project: {
                     name: "新規プロジェクト",
                     description: "プロジェクトの説明",
                     due_date: "2026-12-31"
                   }
                 }
          end.to change(Project, :count).by(1)

          created_project = Project.last
          membership = TeamMembership.find_by!(
            team: team,
            user: user,
            status: "active"
          )

          expect(created_project.team).to eq(team)
          expect(created_project.created_by).to eq(user)
          expect(created_project.assignee_membership).to eq(membership)
          expect(created_project.name).to eq("新規プロジェクト")
          expect(created_project.description).to eq("プロジェクトの説明")
          expect(created_project.due_date).to eq(Date.new(2026, 12, 31))
          expect(created_project.status).to eq("順調")

          expect(response).to redirect_to(
            team_project_path(team, created_project)
          )
          expect(flash[:notice]).to eq("プロジェクトを作成しました。")
        end
      end
    end

    context "Guestの場合" do
      it "プロジェクトを作成できず403を返す" do
        guest = create(:user, confirmed_at: Time.current)
        create(:team_membership, team: team, user: guest, role: "guest")

        sign_in(guest)

        expect do
          post team_projects_path(team),
               params: {
                 project: { name: "新規プロジェクト" }
               }
        end.not_to change(Project, :count)

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "チームに所属していない場合" do
      it "プロジェクトを作成できず403を返す" do
        user = create(:user, confirmed_at: Time.current)

        sign_in(user)

        expect do
          post team_projects_path(team),
               params: {
                 project: { name: "新規プロジェクト" }
               }
        end.not_to change(Project, :count)

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "入力内容が不正な場合" do
      it "プロジェクトを作成せず、エラーを返す" do
        sign_in(owner)

        expect do
          post team_projects_path(team),
               params: {
                 project: { name: "" }
               }
        end.not_to change(Project, :count)

        expect(response).to have_http_status(:unprocessable_content)
      end

      it "プロジェクト名が未送信の場合は作成せず、エラーを返す" do
        sign_in(owner)

        expect do
          post team_projects_path(team),
               params: {
                 project: {
                   description: "プロジェクトの説明"
                 }
               }
        end.not_to change(Project, :count)

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        expect do
          post team_projects_path(team),
               params: {
                 project: { name: "新規プロジェクト" }
               }
        end.not_to change(Project, :count)

        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "GET /teams/:team_id/projects/:id" do
    context "Owner・Member・Guestの場合" do
      %w[owner member guest].each do |role|
        it "#{role}はプロジェクト詳細を取得できる" do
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

          get team_project_path(team, project)

          expect(response).to have_http_status(:ok)
        end
      end
    end

    context "チームに所属していない場合" do
      it "プロジェクト詳細を取得できず403を返す" do
        user = create(:user, confirmed_at: Time.current)

        sign_in(user)

        get team_project_path(team, project)

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "別チームのプロジェクトを指定した場合" do
      it "プロジェクトを取得できず404を返す" do
        another_team = create(:team)
        another_project = create(
          :project,
          team: another_team,
          created_by: owner
        )

        sign_in(owner)

        get team_project_path(team, another_project)

        expect(response).to have_http_status(:not_found)
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        get team_project_path(team, project)

        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "GET /teams/:team_id/projects/:id/edit" do
    context "Owner・Memberの場合" do
      %w[owner member].each do |role|
        it "#{role}はプロジェクト編集画面を取得できる" do
          user = if role == "owner"
                   owner
                 else
                   member = create(:user, confirmed_at: Time.current)
                   create(
                     :team_membership,
                     team: team,
                     user: member,
                     role: "member"
                   )
                   member
                 end

          sign_in(user)

          get edit_team_project_path(team, project)

          expect(response).to have_http_status(:ok)
        end
      end
    end

    context "Guestの場合" do
      it "プロジェクト編集画面を取得できず403を返す" do
        guest = create(:user, confirmed_at: Time.current)
        create(:team_membership, team: team, user: guest, role: "guest")

        sign_in(guest)

        get edit_team_project_path(team, project)

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "アーカイブ済みの場合" do
      it "プロジェクト編集画面を取得できず403を返す" do
        project.update!(archived_at: Time.current)

        sign_in(owner)

        get edit_team_project_path(team, project)

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        get edit_team_project_path(team, project)

        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "PATCH /teams/:team_id/projects/:id" do
    context "Ownerの場合" do
      it "プロジェクト情報を更新できる" do
        sign_in(owner)

        patch team_project_path(team, project),
              params: {
                project: {
                  name: "変更後のプロジェクト",
                  description: "変更後の説明",
                  due_date: "2027-01-31",
                  status: "リスクあり"
                }
              }

        expect(response).to redirect_to(team_project_path(team, project))
        expect(flash[:notice]).to eq("プロジェクトを更新しました。")

        project.reload

        expect(project.name).to eq("変更後のプロジェクト")
        expect(project.description).to eq("変更後の説明")
        expect(project.due_date).to eq(Date.new(2027, 1, 31))
        expect(project.status).to eq("リスクあり")
      end

      it "同じチームのMemberに担当者を変更できる" do
        member = create(:user)
        membership = create(
          :team_membership,
          team: team,
          user: member,
          role: "member"
        )

        sign_in(owner)

        patch team_project_path(team, project),
              params: {
                project: {
                  assignee_membership_id: membership.id
                }
              }

        expect(response).to redirect_to(team_project_path(team, project))
        expect(project.reload.assignee_membership).to eq(membership)
      end
    end

    context "Memberの場合" do
      it "プロジェクト情報を更新できる" do
        member = create(:user, confirmed_at: Time.current)
        create(
          :team_membership,
          team: team,
          user: member,
          role: "member"
        )

        sign_in(member)

        patch team_project_path(team, project),
              params: {
                project: {
                  name: "Memberによる更新"
                }
              }

        expect(response).to redirect_to(team_project_path(team, project))
        expect(project.reload.name).to eq("Memberによる更新")
      end
    end

    context "Guestの場合" do
      it "プロジェクトを更新できず403を返す" do
        guest = create(:user, confirmed_at: Time.current)
        create(
          :team_membership,
          team: team,
          user: guest,
          role: "guest"
        )

        sign_in(guest)

        patch team_project_path(team, project),
              params: {
                project: {
                  name: "更新されてはいけない名前"
                }
              }

        expect(response).to have_http_status(:forbidden)
        expect(project.reload.name).to eq("変更前のプロジェクト")
      end
    end

    context "チームに所属していない場合" do
      it "プロジェクトを更新できず403を返す" do
        user = create(:user, confirmed_at: Time.current)

        sign_in(user)

        patch team_project_path(team, project),
              params: {
                project: {
                  name: "更新されてはいけない名前"
                }
              }

        expect(response).to have_http_status(:forbidden)
        expect(project.reload.name).to eq("変更前のプロジェクト")
      end
    end

    context "別チームのプロジェクトを指定した場合" do
      it "プロジェクトを取得できず404を返す" do
        another_team = create(:team)
        another_project = create(
          :project,
          team: another_team,
          created_by: owner
        )

        sign_in(owner)

        patch team_project_path(team, another_project),
              params: {
                project: {
                  name: "更新されてはいけない名前"
                }
              }

        expect(response).to have_http_status(:not_found)
        expect(another_project.reload.name).to eq("テストプロジェクト")
      end
    end

    context "担当者の指定が不正な場合" do
      it "Guestを指定すると更新全体を拒否する" do
        guest = create(:user)
        membership = create(
          :team_membership,
          team: team,
          user: guest,
          role: "guest"
        )

        sign_in(owner)

        patch team_project_path(team, project),
              params: {
                project: {
                  name: "更新されてはいけない名前",
                  assignee_membership_id: membership.id
                }
              }

        expect(response).to have_http_status(:unprocessable_content)

        expect(project.reload.name).to eq("変更前のプロジェクト")
        expect(project.assignee_membership).to eq(owner_membership)
      end

      it "別チームのMembershipを担当者に指定すると更新を拒否する" do
        another_team = create(:team)
        another_user = create(:user)
        membership = create(
          :team_membership,
          team: another_team,
          user: another_user,
          role: "member"
        )

        sign_in(owner)

        patch team_project_path(team, project),
              params: {
                project: {
                  name: "更新されてはいけない名前",
                  assignee_membership_id: membership.id
                }
              }

        expect(response).to have_http_status(:unprocessable_content)
        expect(project.reload.name).to eq("変更前のプロジェクト")
        expect(project.assignee_membership).to eq(owner_membership)
      end
    end

    context "入力内容が不正な場合" do
      it "プロジェクト名が空の場合は更新せずエラーを返す" do
        sign_in(owner)

        patch team_project_path(team, project),
              params: {
                project: {
                  name: ""
                }
              }

        expect(response).to have_http_status(:unprocessable_content)

        expect(project.reload.name).to eq("変更前のプロジェクト")
      end
    end

    context "アーカイブ済みの場合" do
      it "プロジェクトを更新できず403を返す" do
        project.update!(archived_at: Time.current)

        sign_in(owner)

        patch team_project_path(team, project),
              params: {
                project: {
                  name: "更新されてはいけない名前"
                }
              }

        expect(response).to have_http_status(:forbidden)
        expect(project.reload.name).to eq("変更前のプロジェクト")
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        patch team_project_path(team, project),
              params: {
                project: {
                  name: "更新されてはいけない名前"
                }
              }

        expect(response).to redirect_to(new_user_session_path)
        expect(project.reload.name).to eq("変更前のプロジェクト")
      end
    end
  end

  describe "DELETE /teams/:team_id/projects/:id" do
    before do
      project
    end

    context "Ownerの場合" do
      it "プロジェクトを削除してチーム画面へリダイレクトする" do
        sign_in(owner)

        expect do
          delete team_project_path(team, project)
        end.to change(Project, :count).by(-1)

        expect(response).to redirect_to(team_path(team))
        expect(flash[:notice]).to eq("プロジェクトを削除しました。")
      end
    end

    context "Memberの場合" do
      it "プロジェクトを削除できる" do
        member = create(:user, confirmed_at: Time.current)
        create(
          :team_membership,
          team: team,
          user: member,
          role: "member"
        )

        sign_in(member)

        expect do
          delete team_project_path(team, project)
        end.to change(Project, :count).by(-1)

        expect(response).to redirect_to(team_path(team))
      end
    end

    context "Guestの場合" do
      it "プロジェクトを削除できず403を返す" do
        guest = create(:user, confirmed_at: Time.current)
        create(:team_membership, team: team, user: guest, role: "guest")

        sign_in(guest)

        expect do
          delete team_project_path(team, project)
        end.not_to change(Project, :count)

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "チームに所属していない場合" do
      it "プロジェクトを削除できず403を返す" do
        user = create(:user, confirmed_at: Time.current)

        sign_in(user)

        expect do
          delete team_project_path(team, project)
        end.not_to change(Project, :count)

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "別チームのプロジェクトを指定した場合" do
      it "プロジェクトを削除できず404を返す" do
        another_team = create(:team)
        another_project = create(
          :project,
          team: another_team,
          created_by: owner
        )

        sign_in(owner)

        expect do
          delete team_project_path(team, another_project)
        end.not_to change(Project, :count)

        expect(response).to have_http_status(:not_found)
        expect(Project.exists?(another_project.id)).to be true
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        expect do
          delete team_project_path(team, project)
        end.not_to change(Project, :count)

        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "PATCH /teams/:team_id/projects/:id/archive" do
    context "Ownerの場合" do
      it "プロジェクトをアーカイブする" do
        sign_in(owner)

        patch archive_team_project_path(team, project)

        expect(response).to redirect_to(team_path(team))
        expect(flash[:notice]).to eq("プロジェクトをアーカイブしました。")
        expect(project.reload.archived_at).to be_present
      end
    end

    context "Memberの場合" do
      it "プロジェクトをアーカイブできる" do
        member = create(:user, confirmed_at: Time.current)
        create(
          :team_membership,
          team: team,
          user: member,
          role: "member"
        )

        sign_in(member)

        patch archive_team_project_path(team, project)

        expect(response).to redirect_to(team_path(team))
        expect(project.reload.archived_at).to be_present
      end
    end

    context "Guestの場合" do
      it "プロジェクトをアーカイブできず403を返す" do
        guest = create(:user, confirmed_at: Time.current)
        create(:team_membership, team: team, user: guest, role: "guest")

        sign_in(guest)

        patch archive_team_project_path(team, project)

        expect(response).to have_http_status(:forbidden)
        expect(project.reload.archived_at).to be_nil
      end
    end

    context "チームに所属していない場合" do
      it "プロジェクトをアーカイブできず403を返す" do
        user = create(:user, confirmed_at: Time.current)

        sign_in(user)

        patch archive_team_project_path(team, project)

        expect(response).to have_http_status(:forbidden)
        expect(project.reload.archived_at).to be_nil
      end
    end

    context "別チームのプロジェクトを指定した場合" do
      it "プロジェクトをアーカイブできず404を返す" do
        another_team = create(:team)
        another_project = create(
          :project,
          team: another_team,
          created_by: owner
        )

        sign_in(owner)

        patch archive_team_project_path(team, another_project)

        expect(response).to have_http_status(:not_found)
        expect(another_project.reload.archived_at).to be_nil
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        patch archive_team_project_path(team, project)

        expect(response).to redirect_to(new_user_session_path)
        expect(project.reload.archived_at).to be_nil
      end
    end
  end

  describe "GET /teams/:team_id/archived_projects" do
    context "Owner・Member・Guestの場合" do
      %w[owner member guest].each do |role|
        it "#{role}はアーカイブ済みプロジェクト一覧を取得できる" do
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

          get team_archived_projects_path(team)

          expect(response).to have_http_status(:ok)
        end
      end
    end

    context "アーカイブ済みプロジェクトが存在する場合" do
  it "アーカイブ済みのプロジェクトだけを表示する" do
    archived_project = create_project(
      name: "アーカイブ済みプロジェクト",
      archived_at: Time.current
    )
    create_project(name: "通常プロジェクト")

    sign_in(owner)

    get team_archived_projects_path(team)

    expect(response).to have_http_status(:ok)

    displayed_names = displayed_project_names

    expect(displayed_names).to include(archived_project.name)
    expect(displayed_names).not_to include("通常プロジェクト")
  end
    end

    context "アーカイブ済みプロジェクトが存在しない場合" do
      it "空の一覧を表示する" do
        sign_in(owner)

        get team_archived_projects_path(team)

        expect(response).to have_http_status(:ok)
      end
    end

    context "チームに所属していない場合" do
      it "一覧を取得できず403を返す" do
        user = create(:user, confirmed_at: Time.current)

        sign_in(user)

        get team_archived_projects_path(team)

        expect(response).to have_http_status(:forbidden)
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        get team_archived_projects_path(team)

        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end

  describe "PATCH /teams/:team_id/projects/:id/restore" do
    let(:archived_project) do
      create_project(
        name: "アーカイブ済みプロジェクト",
        archived_at: Time.current
      )
    end

    context "Ownerの場合" do
      it "プロジェクトを復元する" do
        sign_in(owner)

        patch restore_team_project_path(team, archived_project)

        expect(response).to redirect_to(
          team_project_path(team, archived_project)
        )
        expect(flash[:notice]).to eq("プロジェクトを復元しました。")
        expect(archived_project.reload.archived_at).to be_nil
      end
    end

    context "Memberの場合" do
      it "プロジェクトを復元できる" do
        member = create(:user, confirmed_at: Time.current)
        create(
          :team_membership,
          team: team,
          user: member,
          role: "member"
        )

        sign_in(member)

        patch restore_team_project_path(team, archived_project)

        expect(response).to redirect_to(
          team_project_path(team, archived_project)
        )
        expect(archived_project.reload.archived_at).to be_nil
      end
    end

    context "Guestの場合" do
      it "プロジェクトを復元できず403を返す" do
        guest = create(:user, confirmed_at: Time.current)
        create(:team_membership, team: team, user: guest, role: "guest")

        sign_in(guest)

        patch restore_team_project_path(team, archived_project)

        expect(response).to have_http_status(:forbidden)
        expect(archived_project.reload.archived_at).to be_present
      end
    end

    context "チームに所属していない場合" do
      it "プロジェクトを復元できず403を返す" do
        user = create(:user, confirmed_at: Time.current)

        sign_in(user)

        patch restore_team_project_path(team, archived_project)

        expect(response).to have_http_status(:forbidden)
        expect(archived_project.reload.archived_at).to be_present
      end
    end

    context "別チームのプロジェクトを指定した場合" do
      it "プロジェクトを復元できず404を返す" do
        another_team = create(:team)
        another_project = create(
          :project,
          team: another_team,
          created_by: owner,
          archived_at: Time.current
        )

        sign_in(owner)

        patch restore_team_project_path(team, another_project)

        expect(response).to have_http_status(:not_found)
        expect(another_project.reload.archived_at).to be_present
      end
    end

    context "ログインしていない場合" do
      it "ログイン画面へリダイレクトする" do
        patch restore_team_project_path(team, archived_project)

        expect(response).to redirect_to(new_user_session_path)
        expect(archived_project.reload.archived_at).to be_present
      end
    end
  end
end
