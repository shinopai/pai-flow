# rubocop:disable Metrics/BlockLength

Rails.application.routes.draw do
  devise_for :users,
             skip: [:registrations],
             controllers: {
               confirmations: "users/confirmations"
             }

  devise_scope :user do
    get "/users/sign_up",
        to: "devise/registrations#new",
        as: :new_user_registration

    post "/users",
         to: "devise/registrations#create",
         as: :user_registration

    get "/users/edit",
        to: "users/registrations#edit",
        as: :edit_user_registration

    patch "/users",
         to: "users/registrations#update"
  end

  patch "/users/task_display_preferences",
        to: "users/task_display_preferences#update",
        as: :user_task_display_preferences

  get "up" => "rails/health#show", as: :rails_health_check

  resources :teams, only: %i[index new create show edit update] do
    post :select, on: :member

    resources :members,
              controller: "memberships",
              only: %i[index update] do
      get :history, on: :collection
    end

    patch "ownership",
          to: "memberships#transfer_ownership",
          as: :ownership

    resource :membership,
             controller: "memberships",
             only: :destroy

    get "invitations",
        to: "invitations#team_index",
        as: :invitations

    post "invitations",
         to: "invitations#create"

    delete "invitations/:id",
           to: "invitations#destroy",
           as: :invitation

    get "search",
        to: "searches#index",
        as: :search

    get "archived_projects",
        to: "projects#archived",
        as: :archived_projects

    get "my_tasks",
        to: "tasks#my_tasks",
        as: :my_tasks

    resources :projects,
              only: %i[index new create show edit update destroy] do
      patch "tasks/reorder",
            to: "tasks#reorder",
            as: :reorder_tasks

      get "kanban",
          to: "tasks#kanban",
          as: :kanban

      get "calendar",
          to: "tasks#calendar",
          as: :calendar

      patch "tasks/:id/due_date",
            to: "tasks#update_due_date",
            as: :update_task_due_date

      resources :tasks, only: %i[index new create show update destroy] do
        post "subtasks",
             to: "tasks#create_subtask",
             on: :member,
             as: :subtasks

        resources :comments, only: %i[create update destroy]
      end

      member do
        patch :archive
        patch :restore
      end
    end
  end

  resources :invitations, only: %i[index show] do
    member do
      patch :accept
      patch :decline
    end
  end

  root to: redirect("/teams")
end

# rubocop:enable Metrics/BlockLength
