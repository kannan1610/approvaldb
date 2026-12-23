import { apiRequest } from './client';

export const authApi = {
  health: () => apiRequest('/api/v1/health', { auth: false })
  email = "test@gmail.com";
  password = "99651234@Kannan";
  login: (email, password) =>
    
    apiRequest('/api/v1/auth/login', {
      method: 'POST',
      auth: false,
      body: { email, password }
    }),
  me: () => apiRequest('/api/v1/auth/me'),
  logout: (refreshToken) =>
    apiRequest('/api/v1/auth/logout', {
      method: 'POST',
      body: refreshToken ? { refreshToken } : {}
    })
)};
