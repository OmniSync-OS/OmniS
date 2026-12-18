import { useMemo } from 'react';
import { useAuth } from '../auth/AuthProvider';
import { createApi } from './client';

export function useApi() {
  const { getToken } = useAuth();
  return useMemo(() => createApi(getToken), [getToken]);
}
