# Toronto Ruby

Website, Rails powered!

### Requirements
* Ruby: the version in `.ruby-version`
* Node: the version in `.node-version`
* Docker with Compose (Docker Desktop, or Docker Engine with the Compose plugin), for the database
* Rails 8.0

You do not need a local PostgreSQL install.

### Development Setup
Changes should be added via pull request, as a merge to `main` deploys to production (see [Deploying to Production](#deploying-to-production)).

Development, tests and CI use the PostgreSQL container in `compose.yml`, on the same version as production. `compose.yml` sets its version, port and login, and `config/database.yml` already points at it, so there is nothing to configure. Its data lives in a Docker volume and stays when the container stops.

ActionText is wired up (and pulls in ActiveStorage), so `libvips` is required even though no page currently uses uploads.

`.ruby-version` and `.node-version` set the Ruby and Node versions; the `Gemfile` and the `Dockerfile` Node install read them. `.tool-versions` holds the same versions for asdf, and `ARG RUBY_VERSION` in the `Dockerfile` holds the Ruby version for the base image. To change a version, change it in all of these files: CI fails when they do not agree. After a Ruby change, run `bundle install` so that `Gemfile.lock` records the new version, because CI and the Docker build do not update the lockfile. CI and the Docker build install the official Node release; asdf installs Node through node-build, which can add a new release some days after it comes out.

The `postgres` image in `compose.yml` pins the PostgreSQL version that production runs on Dokku. CI cannot compare the two, so when the production database is upgraded, change the image to the same version.

The storage configuration is provided in a `.sample` file. Copy it to `config/storage.yml`, which is git ignored, so you can set up your local environment as needed.

1. Pull/clone the repo
1. Run `bundle install`
1. Run `npm install`
1. Run `cp ./config/storage.yml.sample ./config/storage.yml`
1. Run `docker compose up -d --wait db` - starts the database
1. Run `bundle exec rails db:setup` - creates, loads and seeds the development and test databases

This should get the application setup and ready to run.

#### Moving from a local PostgreSQL
`config/database.yml` used to be git ignored and copied from a sample. It is now in the repository, so `git pull` stops with an error while your old copy is in place. Move it aside first, then pull and continue from the step that starts the database:

```
mv config/database.yml tmp/database.yml.old
git pull
```

The container starts with empty databases, and `db:setup` seeds them. To keep the data of your old development database, dump it from your local PostgreSQL and load the dump into the container in place of `db:setup`. If your old `database.yml` set a host, user or password, give them to `pg_dump` with `-h` and `-U`. `db:prepare` then runs the migrations that the dump does not have yet.

```
pg_dump --no-owner --no-privileges site_v2_development > tmp/site_v2_development.sql
docker compose up -d --wait db
bin/rails db:create
docker compose exec -T db psql -U postgres -v ON_ERROR_STOP=1 site_v2_development < tmp/site_v2_development.sql
bin/rails db:prepare
```

When the container works for you, you can delete `tmp/database.yml.old` and stop or uninstall your local PostgreSQL.

### Admin authentication
Admin access (creating/editing events) is gated behind a login screen backed by a `User` model with `has_secure_password`. Admin users are seeded from the encrypted credentials under the `admins:` key — add or update entries there and run `bin/rails admins:sync` to upsert. `db:seed` and every deploy run it too. The credentials file also holds the `active_record_encryption` keys used to encrypt `password_digest` and `session_token` at rest. To rotate or add admins:

```
bin/rails credentials:edit
# then:
bin/rails admins:sync
```

The default seeded admin is `trbadmin`.

### Running locally
To run the application locally, in two separate consoles:
1. Run `bin/dev` - starts the database, then watches and rebuilds JS and CSS (runs `Procfile.dev` via foreman)
1. Run `bin/rails s` - starts the Rails server

To run the tests, the database must be running: `bin/dev` starts it, or run `docker compose up -d --wait db`, then `bin/rails test:all`.

The database keeps running after you stop `bin/dev`. Other database commands:
* `docker compose stop` - stops the database and keeps its data
* `docker compose down --volumes` - deletes the database and its data; run `bin/rails db:setup` afterwards to start fresh
* `docker compose exec db psql -U postgres site_v2_development` - opens `psql` on the development database

#### Updating after a pull
A pull can change the gems, the node modules, the database schema or the database version. After each pull, run:

1. `bundle install`
1. `npm install`
1. `docker compose up -d --wait db` - also starts a new database version when `compose.yml` changes its image
1. `bin/rails db:prepare` - runs new migrations

A new major PostgreSQL version keeps its data in its own directory of the volume, so it starts with empty databases; `db:prepare` creates and seeds them.

### Deploying to Production
This application is deployed via Dockerfile, so changes that will affect dependencies, etc should be reflected in the `Dockerfile`.

A push to `main` runs the tests, and the `deploy` job in `.github/workflows/tests.yml` deploys only after they pass. The job reads the message of the commit that lands on `main`: if it contains `[skip deploy]` (in any case), the tests run and the deploy does not. A squash merge builds that message from the PR title and every commit message on the branch, so a commit that only mentions the marker also skips the deploy. Edit the squash message at merge time to add or remove it.

A newer push to `main` cancels a run that waits for an older one. If the newer push skips the deploy, the commits of the cancelled run do not reach production either, so after a skipped deploy check that the commit before it deployed.


