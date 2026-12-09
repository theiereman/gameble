import { defineConfig } from 'vitest/config'

// The root vite.config.ts loads RubyPlugin, which roots Vite in app/frontend,
// so the tests run from here, without it. Vitest empties every stylesheet a
// test imports, raw ones included, unless it matches the css include.
const css = { include: [/styles\/[\w-]+\.css/] }

export default defineConfig({
  test: {
    css,
    projects: [
      {
        extends: true,
        test: {
          name: 'unit',
          include: ['app/frontend/lib/**/*.test.ts'],
          environment: 'node',
        },
      },
      {
        extends: true,
        test: {
          name: 'dom',
          include: ['app/frontend/controllers/**/*.test.ts', 'app/frontend/test/**/*.test.ts'],
          environment: 'happy-dom',
          setupFiles: ['app/frontend/test/setup.ts'],
        },
      },
    ],
  },
})
