# bun installs dependencies (owns bun.lock); node runs the build and the server —
# @react-router/dev's build crashes under the bun runtime (babel interop).
FROM oven/bun:1-alpine AS deps
WORKDIR /app
COPY package.json bun.lock ./
RUN bun install --frozen-lockfile

FROM oven/bun:1-alpine AS prod-deps
WORKDIR /app
COPY package.json bun.lock ./
RUN bun install --frozen-lockfile --production

FROM node:24-alpine AS build
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

FROM node:24-alpine
RUN addgroup -S approot && adduser -S approot -G approot
WORKDIR /app
COPY --chown=approot:approot package.json ./
COPY --from=prod-deps --chown=approot:approot /app/node_modules ./node_modules
COPY --from=build --chown=approot:approot /app/build ./build
USER approot
EXPOSE 3000
CMD ["npm", "run", "start"]
