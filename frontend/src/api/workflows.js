import { apiRequest } from './client';

export const workflowsApi = {
  list: (status = '') => {
    const qs = status ? `?status=${encodeURIComponent(status)}` : '';
    return apiRequest(`/api/v1/workflows${qs}`);
  },
  get: (id) => apiRequest(`/api/v1/workflows/${id}`),
  roles: () => apiRequest('/api/v1/workflows/roles'),
  create: (data) =>
    apiRequest('/api/v1/workflows', {
      method: 'POST',
      body: data
    }),
  update: (id, data) =>
    apiRequest(`/api/v1/workflows/${id}`, {
      method: 'PUT',
      body: data
    }),
  createVersion: (id) =>
    apiRequest(`/api/v1/workflows/${id}/versions`, {
      method: 'POST'
    }),
  publishVersion: (id, versionId) =>
    apiRequest(`/api/v1/workflows/${id}/versions/${versionId}/publish`, {
      method: 'POST'
    }),
  archiveVersion: (id, versionId) =>
    apiRequest(`/api/v1/workflows/${id}/versions/${versionId}/archive`, {
      method: 'POST'
    })
};
