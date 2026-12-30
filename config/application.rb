require_relative "boot"

require "rails/all"

Bundler.require(*Rails.groups)

module PaiFlow
  class Application < Rails::Application
    config.load_defaults 8.1

    config.autoload_lib(ignore: %w[assets tasks])

    # 日本語ロケール
    config.i18n.default_locale = :ja

    # タイムゾーン
    config.time_zone = "Asia/Tokyo"
  end
end
