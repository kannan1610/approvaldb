import { apiRequest } from './client';

export const usersApi = {
  list: (params = {}) => {
    const qs = new URLSearchParams();
    if (params.page) qs.set('page', params.page);
    if (params.limit) qs.set('limit', params.limit);
    if (params.search) qs.set('search', params.search);
    if (params.departmentId) qs.set('departmentId', params.departmentId);
    if (params.isActive !== '' && params.isActive !== undefined) qs.set('isActive', params.isActive);
    const query = qs.toString();
    return apiRequest(`/api/v1/users${query ? `?${query}` : ''}`);
  },
  get: (id) => apiRequest(`/api/v1/users/${id}`),
  create: (data) =>
    apiRequest('/api/v1/users', {
      method: 'POST',
      body: data
    }),
  update: (id, data) =>
    apiRequest(`/api/v1/users/${id}`, {
      method: 'PUT',
      body: data
    }),
  deactivate: (id) =>
    apiRequest(`/api/v1/users/${id}`, {
      method: 'DELETE'
    }),
  listInactive: (params = {}) => {
    const qs = new URLSearchParams();
    if (params.page) qs.set('page', params.page);
    if (params.limit) qs.set('limit', params.limit);
    if (params.search) qs.set('search', params.search);
    const query = qs.toString();
    return apiRequest(`/api/v1/users/inactive${query ? `?${query}` : ''}`);
  },
  hardDelete: (id) =>
    apiRequest(`/api/v1/users/${id}/permanent`, {
      method: 'DELETE'
    }),
  assignRoles: (id, roleIds) =>
    apiRequest(`/api/v1/users/${id}/roles`, {
      method: 'PUT',
      body: { roleIds }
    })
};
