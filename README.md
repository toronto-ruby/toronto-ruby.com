# Toronto Ruby

Website, Rails powered!

### Requirements
* Ruby: the version in `.ruby-version`
* Node: the version in `.node-version`
* PSQL >= 14
* Rails 8.0

### Development Setup
Changes should be added via pull request, as a merge to `main` deploys to production (see [Deploying to Production](#deploying-to-production)). The application relies on a PostgreSQL instance for its database, so make sure to set that up for your local environment.

ActionText is wired up (and pulls in ActiveStorage), so `libvips` is required even though no page currently uses uploads.

`.ruby-version` and `.node-version` set the Ruby and Node versions; the `Gemfile` and the `Dockerfile` Node install read them. `.tool-versions` holds the same versions for asdf, and `ARG RUBY_VERSION` in the `Dockerfile` holds the Ruby version for the base image. To change a version, change it in all of these files: CI fails when they do not agree. After a Ruby change, run `bundle install` so that `Gemfile.lock` records the new version, because CI and the Docker build do not update the lockfile. CI and the Docker build install the official Node release; asdf installs Node through node-build, which can add a new release some days after it comes out.

The database and storage configurations are provided in a `.sample` file, make sure you copy those and rename them to the correct `.yml` file. These files are git ignored, so you can set up your local environment as needed.

1. Pull/clone the repo
1. Run `bundle install`
1. Run `npm install`
1. Run `cp ./config/database.yml.sample ./config/database.yml`
1. Run `cp ./config/storage.yml.sample ./config/storage.yml`
1. Edit the two files above as needed.
1. Run `bundle exec rails db:setup`

This should get the application setup and ready to run.

### Admin authentication
Admin access (creating/editing events) is gated behind a login screen backed by a `User` model with `has_secure_password`. Admin users are seeded from the encrypted credentials under the `admins:` key — add or update entries there and run `bin/rails admins:sync` to upsert. `db:seed` and every deploy run it too. The credentials file also holds the `active_record_encryption` keys used to encrypt `password_digest` and `session_token` at rest. To rotate or add admins:

```
bin/rails credentials:edit
# then:
bin/rails admins:sync
```

The default seeded admin is `trbadmin`.

To run the application locally, in two separate consoles:
1. Run `bin/dev` - watches and rebuilds JS and CSS (runs `Procfile.dev` via foreman)
1. Run `bin/rails s` - starts the Rails server

### Deploying to Production
This application is deployed via Dockerfile, so changes that will affect dependencies, etc should be reflected in the `Dockerfile`.

A push to `main` runs the tests, and the `deploy` job in `.github/workflows/tests.yml` deploys only after they pass. The job reads the message of the commit that lands on `main`: if it contains `[skip deploy]` (in any case), the tests run and the deploy does not. A squash merge builds that message from the PR title and every commit message on the branch, so a commit that only mentions the marker also skips the deploy. Edit the squash message at merge time to add or remove it.

A newer push to `main` cancels a run that waits for an older one. If the newer push skips the deploy, the commits of the cancelled run do not reach production either, so after a skipped deploy check that the commit before it deployed.


