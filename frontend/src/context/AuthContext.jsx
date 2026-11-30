import React, { createContext, useCallback, useContext, useEffect, useState } from 'react';
import { authApi } from '../api/auth';
import { clearStoredTokens, getStoredTokens, setStoredTokens } from '../api/client';

const AuthContext = createContext(null);

export function AuthProvider({ children }) {
  const [user, setUser] = useState(null);
  const [loading, setLoading] = useState(true);

  const hydrateUser = useCallback(async () => {
    const { accessToken } = getStoredTokens();
    if (!accessToken) {
      setUser(null);
      setLoading(false);
      return;
    }

    try {
      const res = await authApi.me();
      setUser(res.data);
    } catch {
      clearStoredTokens();
      setUser(null);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    hydrateUser();

    const handleUnauthorized = () => {
      setUser(null);
    };
    window.addEventListener('wfa:unauthorized', handleUnauthorized);
    return () => window.removeEventListener('wfa:unauthorized', handleUnauthorized);
  }, [hydrateUser]);

  const login = async (email, password) => {
    const res = await authApi.login(email, password);
    const { accessToken, refreshToken, user: loggedInUser } = res.data;
    setStoredTokens(accessToken, refreshToken);
    setUser(loggedInUser);
    return loggedInUser;
  };

  const logout = async () => {
    const { refreshToken } = getStoredTokens();
    try {
      await authApi.logout(refreshToken);
    } catch {
      // Proceed with local sign-out even if server revoke fails
    } finally {
      clearStoredTokens();
      setUser(null);
    }
  };

  const hasPermission = useCallback(
    (perm) => {
      if (!user?.permissions) return false;
      return user.permissions.includes(perm);
    },
    [user]
  );

  const hasRole = useCallback(
    (role) => {
      if (!user?.roles) return false;
      return user.roles.includes(role);
    },
    [user]
  );

  return (
    <AuthContext.Provider
      value={{
        user,
        loading,
        isAuthenticated: Boolean(user),
        login,
        logout,
        refreshMe: hydrateUser,
        hasPermission,
        hasRole
      }}
    >
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) {
    throw new Error('useAuth must be used within AuthProvider');
  }
  return ctx;
}
