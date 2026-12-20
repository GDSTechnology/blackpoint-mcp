import { configDefaults, defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    environment: 'node',
    // GDS: the vendored client (packages/*) runs its own suite with its own
    // setup file via `npm test --workspaces`.
    exclude: [...configDefaults.exclude, 'packages/**'],
  },
});
