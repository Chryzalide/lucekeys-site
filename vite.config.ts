import { defineConfig } from 'vite';

const fromRoot = (relativePath: string): string =>
  decodeURIComponent(new URL(relativePath, import.meta.url).pathname);

export default defineConfig({
  base: '/',
  build: {
    target: 'es2022',
    outDir: 'dist',
    emptyOutDir: true,
    rollupOptions: {
      input: {
        main: fromRoot('./index.html'),
        guide: fromRoot('./guide/index.html'),
        flash: fromRoot('./flash/index.html'),
      },
    },
  },
  server: {
    host: '127.0.0.1',
    port: 5174,
  },
  preview: {
    host: '127.0.0.1',
    port: 4174,
  },
});
