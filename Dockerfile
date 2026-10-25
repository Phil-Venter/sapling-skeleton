# Installs the dependencies without dev packages, then runs the app on FrankenPHP in classic mode, where each request
# starts fresh, as Sapling expects.
FROM composer:2 AS vendor

WORKDIR /app
COPY composer.json composer.lock* ./
RUN composer install --no-dev --no-scripts --no-autoloader --prefer-dist --no-interaction
COPY . .
RUN composer dump-autoload --no-dev --optimize

FROM dunglas/frankenphp:1-php8.4

# php.ini-production still sends PHP's exact version in an X-Powered-By header.
RUN install-php-extensions opcache \
	&& cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini" \
	&& echo 'expose_php = Off' > "$PHP_INI_DIR/conf.d/expose-php.ini"

# Runs as a user without root, which may still bind port 80 and write the database and certificates in /data and /config.
RUN useradd --system app \
	&& setcap CAP_NET_BIND_SERVICE=+eip /usr/local/bin/frankenphp \
	&& chown -R app:app /data /config

WORKDIR /app
COPY --from=vendor /app /app

# The database lives in /data, a volume FrankenPHP also keeps its certificates in, so it survives a redeploy.
# SERVER_NAME=:80 serves plain HTTP behind a host's proxy. Set it to your domain for automatic HTTPS.
ENV APP_ENV=production \
	DB_FILE=/data/app.db \
	SERVER_NAME=:80

HEALTHCHECK --interval=30s --timeout=5s CMD curl -fsS http://localhost/ping || exit 1

USER app
