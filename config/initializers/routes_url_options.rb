# Propagate action_controller url_options to route helpers used outside controllers
# (e.g. Rails.application.routes.url_helpers included in GraphQL types).
Rails.application.routes.default_url_options =
  Rails.application.config.action_controller.default_url_options || {}
