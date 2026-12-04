# frozen_string_literal: true

max_threads = Integer(ENV.fetch("PUMA_MAX_THREADS", "5"))
min_threads = Integer(ENV.fetch("PUMA_MIN_THREADS", max_threads.to_s))
threads(min_threads, max_threads)

port(Integer(ENV.fetch("PORT", "9292")))
environment(ENV.fetch("APP_ENV", "development"))
pidfile(File.expand_path("../tmp/pids/puma.pid", __dir__))

workers(Integer(ENV.fetch("WEB_CONCURRENCY", "0")))
preload_app! if Integer(ENV.fetch("WEB_CONCURRENCY", "0")).positive?
