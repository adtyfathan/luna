# syntax=docker/dockerfile:1

################################################################################
# Stage 1: Install Composer dependencies
################################################################################
FROM composer:lts AS deps

WORKDIR /app

COPY composer.json composer.lock ./

RUN --mount=type=cache,target=/tmp/cache \
    composer install --no-dev --no-interaction --optimize-autoloader --no-scripts

################################################################################
# Stage 2: Build frontend assets (Vite + Tailwind)
################################################################################
FROM node:20-alpine AS frontend

WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci

COPY . .
RUN npm run build

################################################################################
# Stage 3: Final runtime image
################################################################################
FROM php:8.2-fpm AS final

# Install system dependencies
RUN apt-get update && apt-get install -y \
    libpng-dev \
    libonig-dev \
    libxml2-dev \
    libzip-dev \
    zip \
    unzip \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Install PHP extensions yang dibutuhkan Laravel
RUN docker-php-ext-install \
    pdo_mysql \
    mbstring \
    exif \
    pcntl \
    bcmath \
    gd \
    zip \
    opcache

# Gunakan php.ini untuk production
RUN mv "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"

WORKDIR /var/www/html

# Copy vendor dari stage deps
COPY --from=deps /app/vendor ./vendor

# Copy hasil build Vite dari stage frontend
COPY --from=frontend /app/public/build ./public/build

# Copy seluruh source code aplikasi
COPY . .

# Set permission untuk storage dan cache
RUN chown -R www-data:www-data storage bootstrap/cache \
    && chmod -R 775 storage bootstrap/cache

USER www-data

EXPOSE 9000
CMD ["php-fpm"]