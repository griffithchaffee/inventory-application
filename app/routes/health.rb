# frozen_string_literal: true

module Application
  class Router
    build_branch("/health") do |r|
      r.is do
        r.get do
          r.set_controller_class(Controllers::HealthController)
          r.set_action_class(Actions::Health::ShowAction)
          r.action_instance.render
        end
      end
    end
  end
end
