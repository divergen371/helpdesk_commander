# This file is responsible for configuring your application
# and its dependencies with the aid of the Config module.
#
# This configuration file is loaded before any dependency and
# is restricted to this project.

# General application configuration
import Config

config :spark, formatter: ["Ash.Resource": [section_order: [:postgres]]]

config :ash,
  known_types: [AshPostgres.Timestamptz, AshPostgres.TimestamptzUsec],
  default_belongs_to_type: HelpdeskCommander.Types.BigInt,
  default_string_length_count: :codepoints

config :helpdesk_commander,
  ecto_repos: [HelpdeskCommander.Repo],
  generators: [timestamp_type: :utc_datetime],
  ash_domains: [
    HelpdeskCommander.Accounts,
    HelpdeskCommander.Tasks,
    HelpdeskCommander.Helpdesk
  ]

config :helpdesk_commander, Oban,
  repo: HelpdeskCommander.Repo,
  plugins: [
    {Oban.Plugins.Pruner, max_age: 60 * 60 * 24 * 7},
    {Oban.Plugins.Cron,
     crontab: [
       {"0 3 * * *", HelpdeskCommander.Workers.AnonymizeExpiredUsersWorker},
       {"15 3 * * *", HelpdeskCommander.Workers.UpdateSignaturesWorker},
       {"0 8 * * *", HelpdeskCommander.Workers.DispatchScheduledReportsWorker}
     ]}
  ],
  queues: [default: 10, notifications: 10, integrations: 5, attachments: 5, reports: 5]

config :helpdesk_commander, :remote_ip,
  enabled?: false,
  opts: [headers: ["x-forwarded-for", "x-real-ip"]]

config :helpdesk_commander, :remote_ip,
  enabled?: false,
  opts: [headers: ["x-forwarded-for", "x-real-ip"]]

# Configure the endpoint
config :helpdesk_commander, HelpdeskCommanderWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [html: HelpdeskCommanderWeb.ErrorHTML, json: HelpdeskCommanderWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: HelpdeskCommander.PubSub,
  live_view: [signing_salt: "Ue6MDLbd"]

# Configure the mailer
#
# By default it uses the "Local" adapter which stores the emails
# locally. You can see the emails in your browser, at "/dev/mailbox".
#
# For production it's recommended to configure a different adapter
# at the `config/runtime.exs`.
config :helpdesk_commander, HelpdeskCommander.Mailer, adapter: Swoosh.Adapters.Local

# Configure esbuild (the version is required)
config :esbuild,
  version: "0.25.4",
  helpdesk_commander: [
    args:
      ~w(js/app.js js/theme.js --bundle --target=es2022 --outdir=../priv/static/assets/js --external:/fonts/* --external:/images/* --alias:@=.),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => [Path.expand("../deps", __DIR__), Mix.Project.build_path()]}
  ]

# Configure tailwind (the version is required)
config :tailwind,
  version: "4.1.12",
  helpdesk_commander: [
    args: ~w(
      --input=assets/css/app.css
      --output=priv/static/assets/css/app.css
    ),
    cd: Path.expand("..", __DIR__)
  ]

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
