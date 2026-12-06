module Users
  class RegistrationsController < Devise::RegistrationsController
    layout "application", only: %i[edit update]

    before_action :configure_account_update_params, only: [:update]

    def update
      super
    end

    protected

    def configure_account_update_params
      devise_parameter_sanitizer.permit(
        :account_update,
        keys: [:name]
      )
    end
  end
end
