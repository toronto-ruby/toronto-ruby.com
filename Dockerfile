# syntax = docker/dockerfile:1

# Source of truth for Ruby is .ruby-version. The CI "check-versions" action
# enforces that this ARG default stays aligned with it.
ARG RUBY_VERSION=4.0.10
FROM registry.docker.com/library/ruby:$RUBY_VERSION-slim AS base

# Rails app lives here
WORKDIR /rails

# Set production environment
ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development"


# Throw-away build stage to reduce size of final image
FROM base AS build

# Install packages needed to build gems
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential curl git libpq-dev libvips libyaml-dev pkg-config

# Install Node — the version is read from .node-version. nodejs.org
# publishes each official release with no third-party lag, and the
# SHASUMS256.txt check stops the build on a corrupt or partial download.
COPY .node-version /tmp/.node-version
ENV PATH=/usr/local/node/bin:$PATH
RUN NODE_VERSION="$(tr -d '[:space:]' < /tmp/.node-version)" && \
    case "$(dpkg --print-architecture)" in \
      amd64) NODE_ARCH=x64 ;; \
      arm64) NODE_ARCH=arm64 ;; \
      *) echo "No Node build for $(dpkg --print-architecture)" >&2; exit 1 ;; \
    esac && \
    NODE_TARBALL="node-v${NODE_VERSION}-linux-${NODE_ARCH}.tar.gz" && \
    cd /tmp && \
    curl -fsSLO "https://nodejs.org/dist/v${NODE_VERSION}/${NODE_TARBALL}" && \
    curl -fsSL "https://nodejs.org/dist/v${NODE_VERSION}/SHASUMS256.txt" | grep " ${NODE_TARBALL}\$" | sha256sum -c - && \
    mkdir -p /usr/local/node && \
    tar -xzf "${NODE_TARBALL}" -C /usr/local/node --strip-components=1 && \
    rm -f "${NODE_TARBALL}" /tmp/.node-version

# Install application gems
COPY .ruby-version Gemfile Gemfile.lock ./
RUN bundle install && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git && \
    bundle exec bootsnap precompile --gemfile

# Install node modules
COPY package.json package-lock.json ./
RUN npm ci

# Copy application code
COPY . .

# Use sample configs
RUN mv config/database.yml.production config/database.yml 2>/dev/null || true
RUN mv config/storage.yml.production config/storage.yml 2>/dev/null || true

# Precompile bootsnap code for faster boot times
RUN bundle exec bootsnap precompile app/ lib/

# Precompiling assets for production without requiring secret RAILS_MASTER_KEY
RUN SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile


# Final stage for app image
FROM base

# Install packages needed for deployment
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y curl libjemalloc2 libvips postgresql-client && \
    ln -s "/usr/lib/$(uname -m)-linux-gnu/libjemalloc.so.2" /usr/local/lib/libjemalloc.so && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

# jemalloc fragments memory less than glibc malloc under Puma's threads, so
# the process holds less memory over time. The ENV preloads it into every
# process of the container, including `dokku run` and the postdeploy migration.
ENV LD_PRELOAD="/usr/local/lib/libjemalloc.so"

# Copy built artifacts: gems, application
COPY --from=build /usr/local/bundle /usr/local/bundle
COPY --from=build /rails /rails

# Run and own only the runtime files as a non-root user for security
RUN useradd rails --create-home --shell /bin/bash && \
    chown -R rails:rails db log storage tmp
USER rails:rails

# Entrypoint prepares the database.
ENTRYPOINT ["/rails/bin/docker-entrypoint"]

# Start the server by default, this can be overwritten at runtime
EXPOSE 3000
CMD ["./bin/rails", "server"]
