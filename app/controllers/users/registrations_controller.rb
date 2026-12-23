module Users
  class RegistrationsController < Devise::RegistrationsController
    layout "application", only: %i[edit update]

    before_action :configure_account_update_params, only: [:update]

    protected

    def after_update_path_for(resource)
      edit_user_registration_path
    end

    def configure_account_update_params
      devise_parameter_sanitizer.permit(
        :account_update,
        keys: [:name]
      )
    end
  end
end