export const config = {
  keycloakUrl: import.meta.env.VITE_API_URL as string,
  realm: (import.meta.env.VITE_KEYCLOAK_REALM as string) ?? 'omnisync',
  clientId: (import.meta.env.VITE_KEYCLOAK_CLIENT_ID as string) ?? 'omnisync-web',
};
