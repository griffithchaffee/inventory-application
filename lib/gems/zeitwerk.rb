# frozen_string_literal: true

# Each app/<layer>/ is a root for Application::<Layer>; the layer name is not
# repeated in the path. Needs the ActiveSupport inflections (String#camelize).
Application::ZEITWERK_LAYERS.each do |layer|
  Application.loader.push_dir(Application.paths.app.join(layer), namespace: Application.const_get(layer.camelize))
end

Application.loader.enable_reloading if Application.env.development?
Application.loader.setup
Application.loader.eager_load if Application.env.production? || Application.env.test?
