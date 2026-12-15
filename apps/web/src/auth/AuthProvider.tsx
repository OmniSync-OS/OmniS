import Keycloak from 'keycloak-js';
import { createContext, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import { Center, Loader } from '@mantine/core';
import { config } from '../config';

const keycloak = new Keycloak({ url: config.keycloakUrl, realm: config.realm, clientId: config.clientId });

interface Auth {
  username: string;
  roles: string[];
  hasAnyRole: (...roles: string[]) => boolean;
  logout: () => void;
  getToken: () => Promise<string>;
}

const AuthContext = createContext<Auth | null>(null);
let started = false;

export function AuthProvider({ children }: { children: ReactNode }) {
  const [ready, setReady] = useState(false);

  useEffect(() => {
    if (started) return; // React StrictMode runs effects twice in development
    started = true;
    keycloak
      .init({ onLoad: 'login-required', pkceMethod: 'S256', checkLoginIframe: false })
      .then(() => setReady(true));
  }, []);

  const auth = useMemo<Auth | null>(() => {
    if (!ready) return null;
    const roles = keycloak.tokenParsed?.realm_access?.roles ?? [];
    return {
      username: keycloak.tokenParsed?.preferred_username ?? '',
      roles,
      hasAnyRole: (...wanted) => wanted.some((role) => roles.includes(role)),
      logout: () => void keycloak.logout({ redirectUri: window.location.origin }),
      getToken: async () => {
        await keycloak.updateToken(30);
        return keycloak.token ?? '';
      },
    };
  }, [ready]);

  if (!auth) {
    return (
      <Center h="100vh">
        <Loader />
      </Center>
    );
  }
  return <AuthContext.Provider value={auth}>{children}</AuthContext.Provider>;
}

export function useAuth(): Auth {
  const value = useContext(AuthContext);
  if (!value) throw new Error('useAuth must be used inside AuthProvider');
  return value;
}
