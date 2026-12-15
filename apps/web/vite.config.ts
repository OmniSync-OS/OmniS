import react from '@vitejs/plugin-react';
import { defineConfig, loadEnv } from 'vite';

// In development the browser calls /api on localhost; Vite forwards it to the QA API
// Gateway, so no CORS configuration is needed there. Keycloak is called directly.
export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, '.', '');
  return {
    plugins: [react()],
    server: {
      port: 3000,
      strictPort: true,
      proxy: env.VITE_API_URL
        ? { '/api': { target: env.VITE_API_URL, changeOrigin: true, secure: true } }
        : undefined,
    },
  };
});
