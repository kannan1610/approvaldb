const API_BASE_URL = (import.meta.env.VITE_API_BASE_URL || 'http://localhost:8500/git%20implementation%20test/index.cfm').replace(/\/+$/, '');

const TOKEN_KEYS = {
  access: 'wfa_access_token',
  refresh: 'wfa_refresh_token'
};

export function getStoredTokens() {
  return {
    accessToken: localStorage.getItem(TOKEN_KEYS.access) || '',
    refreshToken: localStorage.getItem(TOKEN_KEYS.refresh) || ''
  };
}

export function setStoredTokens(accessToken, refreshToken) {
  if (accessToken) localStorage.setItem(TOKEN_KEYS.access, accessToken);
  if (refreshToken) localStorage.setItem(TOKEN_KEYS.refresh, refreshToken);
}

export function clearStoredTokens() {
  localStorage.removeItem(TOKEN_KEYS.access);
  localStorage.removeItem(TOKEN_KEYS.refresh);
}

let refreshPromise = null;

async function refreshAccessToken() {
  if (refreshPromise) return refreshPromise;

  const { refreshToken } = getStoredTokens();
  if (!refreshToken) {
    throw new Error('No refresh token available');
  }

  refreshPromise = (async () => {
    const res = await fetch(`${API_BASE_URL}/api/v1/auth/refresh`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ refreshToken })
    });
    const data = await res.json().catch(() => ({}));
    if (!res.ok || !data.success || !data.data?.accessToken) {
      clearStoredTokens();
      throw new Error(data.message || 'Session expired');
    }
    setStoredTokens(data.data.accessToken, data.data.refreshToken);
    return data.data.accessToken;
  })();

  try {
    return await refreshPromise;
  } finally {
    refreshPromise = null;
  }
}

export class ApiError extends Error {
  constructor(message, status, errors = {}) {
    super(message);
    this.status = status;
    this.errors = errors;
  }
}

export async function apiRequest(path, options = {}) {
  const { method = 'GET', body, auth = true, retry = true } = options;
  const headers = {
    Accept: 'application/json',
    ...(body !== undefined ? { 'Content-Type': 'application/json' } : {})
  };

  if (auth) {
    const { accessToken } = getStoredTokens();
    if (accessToken) {
      headers.Authorization = `Bearer ${accessToken}`;
    }
  }

  const res = await fetch(`${API_BASE_URL}${path}`, {
    method,
    headers,
    ...(body !== undefined ? { body: JSON.stringify(body) } : {})
  });

  if (res.status === 401 && auth && retry && getStoredTokens().refreshToken) {
    try {
      await refreshAccessToken();
      return apiRequest(path, { ...options, retry: false });
    } catch {
      clearStoredTokens();
      window.dispatchEvent(new CustomEvent('wfa:unauthorized'));
      throw new ApiError('Session expired. Please sign in again.', 401);
    }
  }

  const payload = await res.json().catch(() => ({
    success: false,
    message: `Unexpected server response (${res.status})`
  }));

  if (!res.ok || payload.success === false) {
    throw new ApiError(
      payload.message || `Request failed with status ${res.status}`,
      res.status,
      payload.errors || {}
    );
  }

  return payload;
}

export { API_BASE_URL };
