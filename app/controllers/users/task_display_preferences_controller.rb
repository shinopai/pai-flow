# frozen_string_literal: true

module Users
  class TaskDisplayPreferencesController < ApplicationController
    before_action :authenticate_user!

    def update
      if current_user.update(task_display_preferences_params)
        head :no_content
      else
        render json: {
          errors: current_user.errors.full_messages
        }, status: :unprocessable_content
      end
    end

    private

    def task_display_preferences_params
      params.expect(
        task_display_preferences: %i[
          last_selected_task_view
          last_selected_task_sort
        ]
      )
    end
  end
end
