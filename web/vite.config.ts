import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({
  base: process.env.BASE_PATH || '/',
  plugins: [react()],
  build: { target: 'safari17' },
  server: { port: 4173, strictPort: true },
  preview: { port: 4173, strictPort: true },
});
