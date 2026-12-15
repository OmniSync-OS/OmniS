export class ApiError extends Error {
  constructor(public status: number, message: string) {
    super(message);
  }
}

type TokenSource = () => Promise<string>;

/** One place for auth header, JSON handling and readable errors (RFC 7807 `detail`). */
export function createApi(getToken: TokenSource) {
  return async function api<T>(path: string, init: RequestInit = {}): Promise<T> {
    const response = await fetch(path, {
      ...init,
      headers: {
        Accept: 'application/json',
        ...(init.body ? { 'Content-Type': 'application/json' } : {}),
        Authorization: `Bearer ${await getToken()}`,
      },
    });
    if (!response.ok) {
      const problem = await response.json().catch(() => null);
      throw new ApiError(response.status, problem?.detail ?? problem?.title ?? `Error ${response.status}`);
    }
    return response.status === 204 ? (undefined as T) : response.json();
  };
}

export type Api = ReturnType<typeof createApi>;
