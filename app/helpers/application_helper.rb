module ApplicationHelper
  def current_team_membership
    @header_team_memberships&.find do |membership|
      membership.team_id == current_user.last_selected_team_id
    end
  end

  def page_title
    title = content_for(:title).to_s
    title = title.sub(/\s*\|\s*Pai\s?Flow\z/i, "").strip

    title = default_page_title if title.blank?

    "#{title} | PaiFlow"
  end

  def page_breadcrumbs
    return [] unless @team.present?

    case [controller_path, action_name]
    when ["projects", "index"]
      [
        { label: @team.name, path: team_path(@team) },
        { label: "プロジェクト一覧" }
      ]

    when ["projects", "new"]
      [
        { label: @team.name, path: team_path(@team) },
        { label: "プロジェクト一覧", path: team_projects_path(@team) },
        { label: "プロジェクト作成" }
      ]

    when ["projects", "edit"]
      [
        { label: @team.name, path: team_path(@team) },
        { label: "プロジェクト一覧", path: team_projects_path(@team) },
        { label: @project.name, path: team_project_path(@team, @project) },
        { label: "プロジェクト編集" }
      ]

    when ["projects", "show"]
      [
        { label: @team.name, path: team_path(@team) },
        { label: "プロジェクト一覧", path: team_projects_path(@team) },
        { label: @project.name }
      ]

    when ["projects", "archived"]
      [
        { label: @team.name, path: team_path(@team) },
        { label: "アーカイブ済みプロジェクト" }
      ]

    when ["tasks", "index"]
      [
        { label: @team.name, path: team_path(@team) },
        { label: @project.name, path: team_project_path(@team, @project) },
        { label: "タスク一覧" }
      ]

    when ["tasks", "new"]
      [
        { label: @team.name, path: team_path(@team) },
        { label: @project.name, path: team_project_path(@team, @project) },
        { label: "タスク一覧", path: team_project_tasks_path(@team, @project) },
        { label: "タスク作成" }
      ]

    when ["tasks", "show"]
      if @parent_task.present?
        [
          { label: @team.name, path: team_path(@team) },
          { label: @project.name, path: team_project_path(@team, @project) },
          {
            label: @parent_task.title,
            path: team_project_task_path(@team, @project, @parent_task)
          },
          { label: @task.title }
        ]
      else
        [
          { label: @team.name, path: team_path(@team) },
          { label: @project.name, path: team_project_path(@team, @project) },
          { label: "タスク一覧", path: team_project_tasks_path(@team, @project) },
          { label: @task.title }
        ]
      end

    when ["tasks", "kanban"]
      [
        { label: @team.name, path: team_path(@team) },
        { label: @project.name, path: team_project_path(@team, @project) },
        { label: "カンバン" }
      ]

    when ["tasks", "calendar"]
      [
        { label: @team.name, path: team_path(@team) },
        { label: @project.name, path: team_project_path(@team, @project) },
        { label: "カレンダー" }
      ]

    when ["tasks", "my_tasks"]
      [
        { label: @team.name, path: team_path(@team) },
        { label: "マイタスク" }
      ]

    when ["searches", "index"]
      [
        { label: @team.name, path: team_path(@team) },
        { label: "検索結果" }
      ]

    when ["memberships", "index"]
      [
        { label: @team.name, path: team_path(@team) },
        { label: "メンバー管理" }
      ]

    when ["memberships", "history"]
      [
        { label: @team.name, path: team_path(@team) },
        { label: "メンバー管理", path: team_members_path(@team) },
        { label: "退出済みメンバー" }
      ]

    when ["invitations", "team_index"]
      [
        { label: @team.name, path: team_path(@team) },
        { label: "メンバー招待" }
      ]

    else
      []
    end
  end

  private

  def default_page_title
    titles = {
      "teams" => {
        "index" => "チーム一覧",
        "new" => "チーム作成",
        "show" => "チームダッシュボード",
        "edit" => "チーム設定"
      },
      "memberships" => {
        "index" => "メンバー管理",
        "history" => "退出済みメンバー"
      },
      "invitations" => {
        "index" => "招待一覧",
        "show" => "招待内容の確認",
        "team_index" => "メンバー招待"
      },
      "searches" => {
        "index" => "検索結果"
      },
      "projects" => {
        "index" => "プロジェクト一覧",
        "new" => "プロジェクト作成",
        "show" => @project&.name || "プロジェクト詳細",
        "edit" => "プロジェクト編集",
        "archived" => "アーカイブ済みプロジェクト"
      },
      "tasks" => {
        "index" => "タスク一覧",
        "new" => "タスク作成",
        "show" => @task&.title || "タスク詳細",
        "kanban" => "カンバン",
        "calendar" => "カレンダー",
        "my_tasks" => "マイタスク"
      },
      "devise/registrations" => {
        "new" => "ユーザー登録",
        "edit" => "プロフィール設定"
      },
      "devise/sessions" => {
        "new" => "ログイン"
      },
      "devise/passwords" => {
        "new" => "パスワード再設定",
        "edit" => "パスワード変更"
      },
      "devise/confirmations" => {
        "new" => "メール認証"
      },
      "devise/unlocks" => {
        "new" => "アカウントロック解除"
      }
    }

    titles.dig(controller_path, action_name) || "PaiFlow"
  end
end
